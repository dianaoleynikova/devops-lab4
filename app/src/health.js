// health.js — health check endpoints
// GET /health/alive  — process is up
// GET /health/ready  — DB connection works

const { Pool } = require('pg');

function registerHealthRoutes(app) {
  const pool = new Pool({
    host: process.env.DB_HOST,
    port: parseInt(process.env.DB_PORT, 10),
    database: process.env.DB_NAME,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    connectionTimeoutMillis: 3000,
  });

  // Liveness: is the process alive?
  app.get('/health/alive', (req, res) => {
    res.status(200).json({ status: 'alive', timestamp: new Date().toISOString() });
  });

  // Readiness: can we reach the DB?
  app.get('/health/ready', async (req, res) => {
    try {
      await pool.query('SELECT 1');
      res.status(200).json({
        status: 'ready',
        db: 'connected',
        timestamp: new Date().toISOString(),
      });
    } catch (err) {
      res.status(503).json({
        status: 'not ready',
        db: 'unreachable',
        error: err.message,
        timestamp: new Date().toISOString(),
      });
    }
  });
}

module.exports = { registerHealthRoutes };
