// Runs before the e2e spec imports the app: points DATABASE_URL at a
// throwaway database (created and dropped by the spec) and fills test secrets.
import { randomBytes } from 'node:crypto';
import '../src/load-env.js';

const server = new URL(
  process.env.DATABASE_URL ??
    'postgres://postgres:postgres@localhost:5432/postgres',
);
const dbName = `nightlife_e2e_${randomBytes(4).toString('hex')}`;
const testUrl = new URL(server);
testUrl.pathname = `/${dbName}`;

process.env.E2E_SERVER_URL = server.toString();
process.env.E2E_DB_NAME = dbName;
process.env.DATABASE_URL = testUrl.toString();
process.env.NODE_ENV = 'test';
process.env.JWT_ACCESS_SECRET ??= 'x'.repeat(40);
process.env.JWT_REFRESH_SECRET ??= 'y'.repeat(40);
process.env.THROTTLE_LIMIT = '10000';
