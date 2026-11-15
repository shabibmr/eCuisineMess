-- Adds the default report recipient(s) to the organization.
-- Run once on databases created before this column existed.
USE `ecuisine_mess`;

ALTER TABLE `mess_organizations`
    ADD COLUMN IF NOT EXISTS `report_email` VARCHAR(255) NULL
    COMMENT 'Default To address(es), comma-separated, when emailing reports'
    AFTER `email`;
