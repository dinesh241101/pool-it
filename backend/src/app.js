require('dotenv').config();
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');

const authRoutes = require('./routes/authRoutes');
const rideRoutes = require('./routes/rideRoutes');
const userRoutes = require('./routes/userRoutes');
const prisma = require('./config/database');
const { isSupabaseConfigured, checkSupabase } = require('./config/supabase');
const { getFirebaseStatus } = require('./config/firebase');

const app = express();

app.use(helmet());
app.use(cors());
app.use(express.json());

const limiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 100,
  message: { error: 'Too many requests, please try again later.' },
  standardHeaders: true,
  legacyHeaders: false,
});
app.use('/api', limiter);

// Stricter limiter for OTP endpoints (separate from /api/auth/firebase login).
const otpLimiter = rateLimit({
  windowMs: 60 * 1000,
  limit: 30,
  message: { error: 'Too many attempts, please try again shortly.' },
  standardHeaders: true,
  legacyHeaders: false,
});
app.use('/api/auth/send-otp', otpLimiter);
app.use('/api/auth/verify-otp', otpLimiter);

app.use('/api/auth', authRoutes);
app.use('/api/rides', rideRoutes);
app.use('/api/users', userRoutes);

app.get('/api/health', (req, res) => {
  res.json({
    status: 'ok',
    service: 'RideMate API',
    version: '1.0.0',
    commit: (process.env.VERCEL_GIT_COMMIT_SHA || 'local').slice(0, 7),
    env: process.env.VERCEL_ENV || process.env.NODE_ENV || 'unknown',
    supabase: isSupabaseConfigured() ? 'configured' : 'not_configured',
    database: prisma.isDatabaseReady() ? 'ready' : 'unavailable',
    firebase: getFirebaseStatus(),
  });
});

// Deep health check: verifies Supabase credentials actually work and reports
// the exact reason when they do not. Useful for diagnosing the OTP 500s.
app.get('/api/health/deep', async (req, res) => {
  const supabase = await checkSupabase();
  const databaseReady = prisma.isDatabaseReady();
  const ok = supabase.ok && databaseReady;

  res.status(ok ? 200 : 503).json({
    status: ok ? 'ok' : 'degraded',
    supabase,
    database: databaseReady ? 'ready' : 'unavailable',
  });
});

app.get('/', (req, res) => {
  res.json({
    service: 'Pool-It API',
    status: 'ok',
    message:
      'Backend is running. Append /api/health for a health check, or use the /api/* endpoints.',
  });
});

app.use((req, res) => {
  res.status(404).json({ error: 'Route not found', path: req.originalUrl });
});

app.use((err, req, res, next) => {
  console.error(err.stack || err);

  if (err.type === 'entity.parse.failed') {
    return res.status(400).json({ error: 'Invalid JSON body' });
  }

  const status = err.status || 500;
  res.status(status).json({
    error: status >= 500 ? 'Internal server error' : err.message || 'Request failed',
  });
});

module.exports = app;
