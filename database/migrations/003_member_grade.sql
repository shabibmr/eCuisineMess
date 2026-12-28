-- Member grade: Senior or Junior. Existing rows default to JUNIOR.
ALTER TABLE `mess_members`
    ADD COLUMN `grade` VARCHAR(20) NOT NULL DEFAULT 'JUNIOR'
        COMMENT 'SENIOR, JUNIOR'
        AFTER `status`;
