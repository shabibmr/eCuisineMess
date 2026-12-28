-- Logo printed at the top of the meal token.
ALTER TABLE `mess_organizations`
    ADD COLUMN `logo_url` VARCHAR(255) NULL
        AFTER `notes`;
