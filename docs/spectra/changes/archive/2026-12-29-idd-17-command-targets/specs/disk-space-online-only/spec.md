## MODIFIED Requirements

### Requirement: Online-only is confined to verified locations

`online-only` SHALL accept a path only when, after every symlink in it is resolved, it lies inside iCloud Drive (`~/Library/Mobile Documents/com~apple~CloudDocs`) or a Dropbox folder (`~/Library/CloudStorage/Dropbox` or `~/Library/CloudStorage/Dropbox-*`): the services whose mechanism was verified; and when it is one of the locations the candidate lists expand to, compared by where they lead and not by hard link. Every other path SHALL be refused with exit status 64 before any file is touched. This list of locations is closed; adding a service requires a verified test of its mechanism on a real Mac first.

#### Scenario: A path outside the verified locations

- **WHEN** `online-only` is given a folder in the home directory outside both locations
- **THEN** it exits 64 and no file reaches the evict step

##### Example: refused paths

| Path | Result |
|---|---|
| `~/Documents` | refused, 64 |
| a OneDrive folder under `~/Library/CloudStorage` | refused, 64 |
| `~/Library/CloudStorage` itself | refused, 64 |
| a symlink inside Dropbox pointing to `~/Documents` | refused, 64 |
| a folder inside iCloud Drive that is on the candidate list | accepted |
| a folder inside iCloud Drive that is not on the candidate list | refused, 64 |
