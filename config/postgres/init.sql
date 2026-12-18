-- Runs once, when the database volume is first created. The main database
-- (sarau_production) is created from POSTGRES_DB; Solid Cache and Solid Queue
-- get their own, so a full cache or a busy queue never slows down searches.
CREATE DATABASE sarau_production_cache OWNER sarau;
CREATE DATABASE sarau_production_queue OWNER sarau;
