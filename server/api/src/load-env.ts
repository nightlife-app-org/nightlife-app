// Side-effect module: import first so .env is in process.env before any
// module (such as ConfigModule.forRoot) reads it. Real env vars win.
try {
  process.loadEnvFile('.env');
} catch {
  // no .env file: rely on the real environment
}
