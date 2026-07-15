This folder must exist before you run Step 2c.

The schema file (01-schema.sql) is generated on YOUR machine by the command in
SETUP.md Step 2c. It is not shipped in this package because it is produced by the
Guacamole image itself and should match whatever image version you are running.

Postgres automatically runs any .sql file in this folder on FIRST database init only.
