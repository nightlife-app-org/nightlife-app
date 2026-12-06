// DataSource for the TypeORM CLI (migrations). Runs from the compiled build:
//   npm run build && npm run migration:run
import '../load-env.js';
import { DataSource } from 'typeorm';
import { validateEnv } from '../config/env.js';
import { buildTypeOrmOptions } from './typeorm.options.js';

export default new DataSource(buildTypeOrmOptions(validateEnv(process.env)));
