// Prisma is created lazily on first use. Importing @prisma/client and calling
// `new PrismaClient()` at module load crashes the whole serverless function
// when the client has not been generated (e.g. `prisma generate` did not run
// during the deploy). That took down every route, including /api/health and
// the Supabase-based auth routes, which do not need Prisma at all.
let prismaInstance = null;
let prismaInitError = null;

function getPrisma() {
  if (prismaInstance) return prismaInstance;
  if (prismaInitError) throw prismaInitError;

  try {
    // Require lazily: this is the line that throws when the client is missing.
    const { PrismaClient } = require('@prisma/client');
    prismaInstance = new PrismaClient();
    return prismaInstance;
  } catch (err) {
    prismaInitError = err;
    console.error('[db] Prisma client unavailable:', err.message);
    throw err;
  }
}

function isDatabaseReady() {
  try {
    getPrisma();
    return true;
  } catch (_) {
    return false;
  }
}

// Keep the existing `const prisma = require('../config/database')` call sites
// working while deferring initialization until a model is actually queried.
const prisma = new Proxy(
  {},
  {
    get(_target, prop) {
      if (typeof prop === 'symbol' || prop === 'then') return undefined;
      if (prop === 'getPrisma') return getPrisma;
      if (prop === 'isDatabaseReady') return isDatabaseReady;

      const client = getPrisma();
      const value = client[prop];
      return typeof value === 'function' ? value.bind(client) : value;
    },
  }
);

module.exports = prisma;
