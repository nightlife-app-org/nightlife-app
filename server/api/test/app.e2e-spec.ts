// Runs against a real Postgres + PostGIS server (DATABASE_URL). Each run
// creates a throwaway database so it never touches dev data.
import type { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { DataSource } from 'typeorm';
import { AppModule } from '../src/app.module.js';
import { configureApp } from '../src/app.setup.js';

// test/setup-e2e.ts picks the database name and points DATABASE_URL at it.
const dbName = process.env.E2E_DB_NAME!;

describe('Nightlife API (e2e)', () => {
  let app: INestApplication;
  let http: ReturnType<typeof request>;
  let db: DataSource;
  let admin: DataSource;

  const register = async (email: string, dateOfBirth = '1995-05-05') => {
    const res = await http
      .post('/api/v1/auth/register')
      .send({
        email,
        password: 'a-good-password',
        displayName: email,
        dateOfBirth,
      })
      .expect(201);
    return res.body.accessToken as string;
  };

  beforeAll(async () => {
    admin = new DataSource({
      type: 'postgres',
      url: process.env.E2E_SERVER_URL,
    });
    await admin.initialize();
    await admin.query(`CREATE DATABASE ${dbName}`);

    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    db = app.get(DataSource);
    await db.runMigrations();
    http = request(app.getHttpServer());
  });

  afterAll(async () => {
    await app?.close();
    await admin?.query(`DROP DATABASE IF EXISTS ${dbName}`);
    await admin?.destroy();
  });

  it('reports health', async () => {
    await http.get('/api/v1/health').expect(200);
  });

  it('returns JSON errors through the global filter', async () => {
    const res = await http.get('/api/v1/does-not-exist').expect(404);
    expect(res.body.statusCode).toBe(404);
  });

  it('rejects under-age sign-ups and duplicate emails', async () => {
    await http
      .post('/api/v1/auth/register')
      .send({
        email: 'kid@e2e.dev',
        password: 'a-good-password',
        displayName: 'Kid',
        dateOfBirth: '2015-01-01',
      })
      .expect(400);
    await register('dup@e2e.dev');
    await http
      .post('/api/v1/auth/register')
      .send({
        email: 'DUP@e2e.dev',
        password: 'a-good-password',
        displayName: 'x',
        dateOfBirth: '1990-01-01',
      })
      .expect(409);
  });

  it('logs in, refreshes, and revokes refresh tokens on logout', async () => {
    await register('login@e2e.dev');
    const login = await http
      .post('/api/v1/auth/login')
      .send({ email: 'login@e2e.dev', password: 'a-good-password' })
      .expect(200);
    await http
      .post('/api/v1/auth/login')
      .send({ email: 'login@e2e.dev', password: 'wrong-password' })
      .expect(401);
    const refreshed = await http
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: login.body.refreshToken })
      .expect(200);
    await http
      .post('/api/v1/auth/logout')
      .set('authorization', `Bearer ${refreshed.body.accessToken}`)
      .expect(204);
    await http
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: login.body.refreshToken })
      .expect(401);
  });

  it('runs the venue onboarding and event flow', async () => {
    const owner = await register('owner@e2e.dev');
    const stranger = await register('stranger@e2e.dev');
    await db.query(`INSERT INTO users (email, password_hash, display_name, date_of_birth, role)
      VALUES ('admin@e2e.dev', 'x', 'Admin', '1990-01-01', 'admin')`);
    const adminId = (
      await db.query(`SELECT id FROM users WHERE email = 'admin@e2e.dev'`)
    )[0].id;
    const adminToken = await app
      .get((await import('@nestjs/jwt')).JwtService)
      .signAsync({
        sub: adminId,
        role: 'admin',
        typ: 'access',
      });

    await http.post('/api/v1/venues').send({}).expect(401);
    const created = await http
      .post('/api/v1/venues')
      .set('authorization', `Bearer ${owner}`)
      .send({
        name: 'Test Club',
        address: 'Av. Test 1',
        city: 'Asunción',
        countryCode: 'PY',
        timezone: 'America/Asuncion',
        latitude: -25.28,
        longitude: -57.61,
        genres: ['techno'],
        openingHours: [{ dayOfWeek: 5, opensAt: '23:00', closesAt: '06:00' }],
      })
      .expect(201);
    const venueId = created.body.id;
    expect(created.body.status).toBe('pending');

    // Pending venues are hidden from the public and from strangers.
    await http.get(`/api/v1/venues/${venueId}`).expect(404);
    await http
      .get(`/api/v1/venues/${venueId}`)
      .set('authorization', `Bearer ${stranger}`)
      .expect(404);
    await http
      .get(`/api/v1/venues/${venueId}`)
      .set('authorization', `Bearer ${owner}`)
      .expect(200);

    await http
      .patch(`/api/v1/venues/${venueId}`)
      .set('authorization', `Bearer ${stranger}`)
      .send({ name: 'Hijacked' })
      .expect(403);
    await http
      .patch(`/api/v1/venues/${venueId}/status`)
      .set('authorization', `Bearer ${owner}`)
      .send({ status: 'approved' })
      .expect(403);
    await http
      .patch(`/api/v1/venues/${venueId}/status`)
      .set('authorization', `Bearer ${adminToken}`)
      .send({ status: 'approved' })
      .expect(200);

    const near = await http
      .get('/api/v1/venues?lat=-25.281&lng=-57.611&radiusKm=2')
      .expect(200);
    expect(near.body.items.map((v: { id: string }) => v.id)).toContain(venueId);
    expect(near.body.items[0].distanceMeters).toBeGreaterThanOrEqual(0);
    const far = await http
      .get('/api/v1/venues?lat=-34.6&lng=-58.38&radiusKm=5')
      .expect(200);
    expect(far.body.items).toHaveLength(0);

    const startsAt = new Date(Date.now() + 86_400_000);
    const endsAt = new Date(startsAt.getTime() + 6 * 3_600_000);
    await http
      .post(`/api/v1/venues/${venueId}/events`)
      .set('authorization', `Bearer ${stranger}`)
      .send({ title: 'Nope', startsAt, endsAt })
      .expect(403);
    await http
      .post(`/api/v1/venues/${venueId}/events`)
      .set('authorization', `Bearer ${owner}`)
      .send({ title: 'Backwards', startsAt: endsAt, endsAt: startsAt })
      .expect(400);
    const event = await http
      .post(`/api/v1/venues/${venueId}/events`)
      .set('authorization', `Bearer ${owner}`)
      .send({
        title: 'Opening Night',
        startsAt,
        endsAt,
        priceFrom: 50000,
        currency: 'pyg',
      })
      .expect(201);
    expect(event.body.status).toBe('draft');
    expect(event.body.currency).toBe('PYG');

    // Drafts are not public.
    let list = await http.get('/api/v1/events').expect(200);
    expect(list.body.items).toHaveLength(0);
    await http.get(`/api/v1/events/${event.body.id}`).expect(404);

    await http
      .patch(`/api/v1/events/${event.body.id}`)
      .set('authorization', `Bearer ${owner}`)
      .send({ status: 'published' })
      .expect(200);
    list = await http.get('/api/v1/events?city=asunción&limit=1').expect(200);
    expect(list.body.items).toHaveLength(1);
    expect(list.body.items[0].venue.name).toBe('Test Club');
    expect(list.body.items[0].priceFrom).toBe(50000);
  });

  it('deletes an account and frees the email', async () => {
    const token = await register('bye@e2e.dev');
    await http
      .delete('/api/v1/me')
      .set('authorization', `Bearer ${token}`)
      .expect(204);
    await http
      .post('/api/v1/auth/login')
      .send({ email: 'bye@e2e.dev', password: 'a-good-password' })
      .expect(401);
    await register('bye@e2e.dev');
  });
});
