-- Add optional company and Senior/Junior classification without changing existing data.
-- Apply before starting the upgraded API. Safe to repeat on MariaDB.
USE `ecuisine_mess`;

ALTER TABLE `mess_members`
    ADD COLUMN IF NOT EXISTS `company_name` VARCHAR(150) NULL AFTER `email`,
    ADD COLUMN IF NOT EXISTS `member_type` ENUM('SENIOR', 'JUNIOR') NULL DEFAULT NULL AFTER `company_name`;
