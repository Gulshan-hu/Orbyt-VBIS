// ============================================================
// ORBYT - Milestone 4: mongodb_part.js
// Task 8: NoSQL component. Run in mongosh:  mongosh orbyt_nosql mongodb_part.js
// Collection: activity_logs (platform activity feed with a flexible "details" object)
// ============================================================

const database = db.getSiblingDB("orbyt_nosql");

// Clean start so the script can be run many times.
database.activity_logs.drop();

// 1. Insert 10 documents. Each event type has different fields inside "details".
database.activity_logs.insertMany([
  { userId: 2, type: "project_created", projectId: 1, createdAt: ISODate("2026-12-01T09:00:00Z"),
    details: { title: "Azerbaijani Sign Language Recognition", status: "looking_for_team" } },
  { userId: 1, type: "joined_project", projectId: 1, createdAt: ISODate("2026-12-02T10:30:00Z"),
    details: { role: "member", via: "connection" } },
  { userId: 3, type: "joined_project", projectId: 1, createdAt: ISODate("2026-12-02T11:10:00Z"),
    details: { role: "member", via: "search" } },
  { userId: 2, type: "task_completed", projectId: 1, createdAt: ISODate("2026-12-05T14:00:00Z"),
    details: { task: "Collect gesture dataset", hoursSpent: 6, tags: ["data", "vision"] } },
  { userId: 1, type: "task_completed", projectId: 1, createdAt: ISODate("2026-12-08T16:45:00Z"),
    details: { task: "Train baseline model", hoursSpent: 9, tags: ["ml"] } },
  { userId: 3, type: "rating_given", projectId: 1, createdAt: ISODate("2026-12-10T12:00:00Z"),
    details: { ratedUserId: 1, overall: 5, communication: 5, comment: "Very helpful team member." } },
  { userId: 4, type: "project_created", projectId: 3, createdAt: ISODate("2026-12-11T08:20:00Z"),
    details: { title: "Arduino Rover", status: "looking_for_team" } },
  { userId: 4, type: "status_changed", projectId: 3, createdAt: ISODate("2026-12-14T18:00:00Z"),
    details: { from: "in_progress", to: "done" } },
  { userId: 5, type: "review_written", projectId: 3, createdAt: ISODate("2026-12-15T09:40:00Z"),
    details: { stars: 4, comment: "Good implementation and creative idea." } },
  { userId: 1, type: "task_completed", projectId: 3, createdAt: ISODate("2026-12-16T13:15:00Z"),
    details: { task: "Write documentation", hoursSpent: 3, tags: ["docs"] } }
]);

print("Inserted documents: " + database.activity_logs.countDocuments());

// 2. Query 1 (find with filter, projection and sort):
//    completed tasks that took 5 or more hours, newest first.
print("\n--- Query 1: task_completed with hoursSpent >= 5, newest first ---");
database.activity_logs
  .find(
    { type: "task_completed", "details.hoursSpent": { $gte: 5 } },
    { _id: 0, userId: 1, projectId: 1, "details.task": 1, "details.hoursSpent": 1, createdAt: 1 }
  )
  .sort({ createdAt: -1 })
  .forEach(doc => printjson(doc));

// 3. Query 2 (aggregate): number of events per type, most frequent first.
print("\n--- Query 2: events per type ---");
database.activity_logs.aggregate([
  { $group: { _id: "$type", events: { $sum: 1 } } },
  { $sort: { events: -1, _id: 1 } }
]).forEach(doc => printjson(doc));

// 4. Bonus aggregate: total hours spent per user (only task_completed documents).
print("\n--- Bonus: hours per user ---");
database.activity_logs.aggregate([
  { $match: { type: "task_completed" } },
  { $group: { _id: "$userId", totalHours: { $sum: "$details.hoursSpent" }, tasks: { $sum: 1 } } },
  { $sort: { totalHours: -1 } }
]).forEach(doc => printjson(doc));

// 5. Index for the most common filter (type + date).
database.activity_logs.createIndex({ type: 1, createdAt: -1 });

/*
 WHY NoSQL FITS THIS DATA
 - Every event type has different fields (a rating has stars, a task has hours and tags, a status change has from/to).
   In SQL this needs many nullable columns or one table per event type; a document stores only the fields it needs.
 - The feed is append-only and rarely joined with other tables, so the lack of joins is not a problem.
 - New event types can be added without ALTER TABLE or a migration.
 - What stays in PostgreSQL: users, projects, connections, ratings (strict relations, constraints, ACID).
*/
