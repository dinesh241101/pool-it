let app;

try {
  app = require('../src/app');
} catch (error) {
  // If an import ever fails we must still answer with JSON. Vercel otherwise
  // returns a plain-text "FUNCTION_INVOCATION_FAILED" page, which the Flutter
  // client cannot parse and shows as the generic "Something went wrong".
  console.error('Fatal error while loading the API app:', error);
  app = (req, res) => {
    res.statusCode = 500;
    res.setHeader('Content-Type', 'application/json');
    res.end(
      JSON.stringify({
        error: 'Backend failed to start',
        detail: error?.message || 'Unknown startup error',
      })
    );
  };
}

module.exports = app;
