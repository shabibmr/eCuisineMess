-- Manual upgrade for an existing ecuisine_mess database.
-- Safe to run more than once. Adds the columns from migrations 002-005
-- and skips any column that is already present.
-- Requires MariaDB 10.0.2 or newer.
--
-- From the server that holds the database:
--   mariadb -u USER -p ecuisine_mess < 006_add_member_and_organization_columns.sql

USE `ecuisine_mess`;

ALTER TABLE `mess_members`
    ADD COLUMN IF NOT EXISTS `grade` VARCHAR(20) NOT NULL DEFAULT 'JUNIOR'
        COMMENT 'SENIOR, JUNIOR'
        AFTER `status`;

ALTER TABLE `mess_members`
    ADD COLUMN IF NOT EXISTS `company_name` VARCHAR(150) NULL
        AFTER `grade`;

ALTER TABLE `mess_organizations`
    ADD COLUMN IF NOT EXISTS `report_email` VARCHAR(255) NULL
        COMMENT 'Default To address(es), comma-separated, when emailing reports'
        AFTER `email`;

ALTER TABLE `mess_organizations`
    ADD COLUMN IF NOT EXISTS `logo_url` VARCHAR(255) NULL
        AFTER `notes`;
