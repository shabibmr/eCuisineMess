# Organization thermal logo

In the Windows client, open **Organization**, choose **Upload logo**, select a static PNG or JPEG (up to 5 MB), review the monochrome preview and click **Save** (or **Create** on a fresh installation). Replace or remove the image using the same controls and save again.

The API stores the thermal-ready monochrome raster in the organization record. No original image or local path is required on another counter. The raster contains no executable/file metadata. Dark artwork on a white or transparent background works best. The logo is fitted to a maximum of 480 x 240 dots, preserving its proportions. On 58 mm paper it is reduced to fit 320 x 160 dots. The current active organization is resolved at print time; replacing or removing the image applies to subsequent prints without restarting.

Both the Windows raw ESC/POS and PDF-driver modes add the logo centered at the top of the meal entitlement slip and rejected-scan slip. Duplicate reprints use the current logo and retain their existing duplicate marker. Existing slip text, token issuance, RFID validation, and printer cut/feed behavior are preserved. If the logo is absent, cannot be loaded within two seconds, or is invalid, print the original text-only slip rather than blocking the issued token.

## Database upgrade

New installs use the current fresh schema. For existing installations, stop the API, back up the database, and apply the additive MariaDB migration before starting the new API:

```sh
mariadb -u <authorized_user> -p < database/migrations/004_organization_thermal_logo.sql
```

The full installer includes the migration at `%ProgramData%\eCuisine Mess\sql\migrations\004_organization_thermal_logo.sql`. It does not execute existing-database migrations automatically. The new logo column is nullable, so existing organizations remain unchanged. The migration is safe to reapply. Follow the release procedure for any other pending migrations independently.

## Acceptance on the Windows counter

1. Upload a black/color logo with transparent regions, save, reopen Organization and check the saved preview.
2. Select 80 mm ESC/POS, tap a valid RFID and verify the centered logo appears **above** the existing heading; check all text, token number, and cut.
3. Repeat with the 58 mm paper setting and confirm no clipping. Repeat using PDF-driver mode if that mode is configured.
4. Verify a rejected scan and a bill reprint are branded. A duplicate reprint retains its warning.
5. Replace the logo and save: the next scan should use the replacement. Remove and save: the next scan should produce the original text-only slip.
6. Confirm a corrupt/oversized file cannot replace the saved image, and unrelated organization/report-recipient changes do not clear it.

The current receipt format is intentionally preserved pending the correct layout reference. Actual dot width, raster-command support, and darkness must be checked on the deployed thermal printer.
