-- Runs once on first container init (mounted into /docker-entrypoint-initdb.d).
-- The default MariaDB env vars only grant the app user rights on the primary
-- database; the test database (<name>_test) needs its own grant so
-- `rails db:create` and the test suite can create/drop it.
GRANT ALL PRIVILEGES ON `vacation\_planner%`.* TO 'vacation_planner'@'%';
FLUSH PRIVILEGES;
