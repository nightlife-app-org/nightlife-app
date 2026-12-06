import type { MigrationInterface, QueryRunner } from 'typeorm';

export class Init1765015200000 implements MigrationInterface {
  name = 'Init1765015200000';

  async up(q: QueryRunner): Promise<void> {
    await q.query(`CREATE EXTENSION IF NOT EXISTS postgis`);
    await q.query(`CREATE EXTENSION IF NOT EXISTS pgcrypto`);

    await q.query(`CREATE TYPE user_role AS ENUM ('user', 'admin')`);
    await q.query(`
      CREATE TABLE users (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        email varchar(320) NOT NULL,
        password_hash varchar(255) NOT NULL,
        display_name varchar(80) NOT NULL,
        date_of_birth date NOT NULL,
        role user_role NOT NULL DEFAULT 'user',
        token_version integer NOT NULL DEFAULT 0,
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now(),
        deleted_at timestamptz
      )`);
    await q.query(
      `CREATE UNIQUE INDEX users_email_key ON users (lower(email)) WHERE deleted_at IS NULL`,
    );

    await q.query(
      `CREATE TYPE venue_status AS ENUM ('pending', 'approved', 'suspended')`,
    );
    await q.query(`
      CREATE TABLE venues (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        slug varchar(120) NOT NULL UNIQUE,
        name varchar(120) NOT NULL,
        description text NOT NULL DEFAULT '',
        address varchar(255) NOT NULL,
        city varchar(80) NOT NULL,
        country_code char(2) NOT NULL,
        timezone varchar(64) NOT NULL,
        location geography(Point, 4326) NOT NULL,
        phone varchar(32),
        website_url varchar(500),
        instagram_handle varchar(64),
        cover_image_url varchar(500),
        min_age smallint NOT NULL DEFAULT 18,
        dress_code varchar(255),
        genres text[] NOT NULL DEFAULT '{}',
        status venue_status NOT NULL DEFAULT 'pending',
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      )`);
    await q.query(
      `CREATE INDEX venues_location_idx ON venues USING gist (location)`,
    );
    await q.query(
      `CREATE INDEX venues_city_status_idx ON venues (city, status)`,
    );

    await q.query(`CREATE TYPE venue_member_role AS ENUM ('owner', 'staff')`);
    await q.query(`
      CREATE TABLE venue_members (
        venue_id uuid NOT NULL REFERENCES venues(id) ON DELETE CASCADE,
        user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        role venue_member_role NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now(),
        PRIMARY KEY (venue_id, user_id)
      )`);

    await q.query(`
      CREATE TABLE venue_opening_hours (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        venue_id uuid NOT NULL REFERENCES venues(id) ON DELETE CASCADE,
        day_of_week smallint NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
        opens_at time NOT NULL,
        closes_at time NOT NULL
      )`);
    await q.query(
      `CREATE INDEX venue_opening_hours_venue_idx ON venue_opening_hours (venue_id)`,
    );

    await q.query(
      `CREATE TYPE event_status AS ENUM ('draft', 'published', 'cancelled')`,
    );
    await q.query(`
      CREATE TABLE events (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        venue_id uuid NOT NULL REFERENCES venues(id) ON DELETE CASCADE,
        title varchar(140) NOT NULL,
        description text NOT NULL DEFAULT '',
        starts_at timestamptz NOT NULL,
        ends_at timestamptz NOT NULL,
        cover_image_url varchar(500),
        genres text[] NOT NULL DEFAULT '{}',
        lineup text[] NOT NULL DEFAULT '{}',
        min_age smallint,
        price_from numeric(10, 2),
        currency char(3),
        status event_status NOT NULL DEFAULT 'draft',
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now(),
        CHECK (ends_at > starts_at)
      )`);
    await q.query(
      `CREATE INDEX events_status_starts_idx ON events (status, starts_at, id)`,
    );
    await q.query(
      `CREATE INDEX events_venue_idx ON events (venue_id, starts_at)`,
    );
  }

  async down(q: QueryRunner): Promise<void> {
    await q.query(`DROP TABLE IF EXISTS events`);
    await q.query(`DROP TYPE IF EXISTS event_status`);
    await q.query(`DROP TABLE IF EXISTS venue_opening_hours`);
    await q.query(`DROP TABLE IF EXISTS venue_members`);
    await q.query(`DROP TYPE IF EXISTS venue_member_role`);
    await q.query(`DROP TABLE IF EXISTS venues`);
    await q.query(`DROP TYPE IF EXISTS venue_status`);
    await q.query(`DROP TABLE IF EXISTS users`);
    await q.query(`DROP TYPE IF EXISTS user_role`);
  }
}
