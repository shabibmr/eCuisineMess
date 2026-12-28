-- Company printed on the member's meal token.
ALTER TABLE `mess_members`
    ADD COLUMN `company_name` VARCHAR(150) NULL
        AFTER `grade`;
