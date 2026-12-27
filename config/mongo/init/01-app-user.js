// Runs once, on an empty data volume. Add collections, indexes or seed data here.
// Auth is off (no root user), so no users are created.
const dbName = process.env.MONGO_INITDB_DATABASE || "app";
const appDb = db.getSiblingDB(dbName);
appDb.createCollection("_devstack");
print(`devstack: initialised database ${dbName}`);
