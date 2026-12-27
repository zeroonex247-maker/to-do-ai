import { config } from "./config/env.js";
import { createDatabase } from "./db/database.js";
import { createApp } from "./app.js";

const db = createDatabase(config.databasePath);
const server = createApp(db);

server.listen(config.port, "0.0.0.0", () => {
  console.log(
    `[todo-ai-backend] listening on http://0.0.0.0:${config.port} (env=${config.nodeEnv}, billing=${config.billingMode})`
  );
});

function shutdown(signal) {
  console.log(`[todo-ai-backend] ${signal} received, closing server...`);
  server.close(() => {
    db.close();
    process.exit(0);
  });
}

process.on("SIGTERM", () => shutdown("SIGTERM"));
process.on("SIGINT", () => shutdown("SIGINT"));
