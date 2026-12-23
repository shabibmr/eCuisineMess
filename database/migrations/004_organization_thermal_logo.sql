-- Add the optional organization thermal logo; existing organizations remain unchanged.
-- Migration 003 is reserved by the member company/type feature (PR #12).
USE `ecuisine_mess`;

ALTER TABLE `mess_organizations`
    ADD COLUMN IF NOT EXISTS `logo_raster` TEXT NULL
    COMMENT 'Versioned monochrome thermal logo raster' AFTER `address_to_print_arabic`;
