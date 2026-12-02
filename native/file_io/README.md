# Native file exchange (Windows x64)

Separate GDExtension for the reviewed editor and roster save paths. Existing
files use Win32 `ReplaceFileW` with a unique backup name; new files use
`MoveFileExW` without `MOVEFILE_REPLACE_EXISTING`. Failures return an error;
when a backup exists and the original name is absent, the extension attempts
to restore it without overwriting a newly created target. If recovery is
uncertain, the GDScript writer leaves its lock and artifacts in place. The
extension does not claim power-loss durability. Microsoft documents special
failure states and backup requirements in [ReplaceFileW](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-replacefilew).

Build on Windows with `./native/file_io/build.ps1`. It uses the same pinned
godot-cpp commit `e83fd0904c13356ed1d4c3d09f8bb9132bdc6b77`, SCons environment
and MSVC toolchain as `native/navigation/build.ps1`; install those dependencies
there first. Godot 4.6.2 selects the checked-in x64 template-release DLL for
both debug and release. A missing class fails writes with `ERR_UNAVAILABLE`;
there is no shell or unsafe Windows fallback. Unix targets use Godot's
same-directory `rename(2)` implementation and require separate platform tests.
DOS and UNC paths are converted to extended-length syntax before the Win32 calls.
Candidate DLL SHA-256: `2eff8c87a50dcf5563264fe5cf18dd7ee945b5e7c25462ee4e961016ab10f691`.

## Recovering an interrupted save

1. Close **all** game/editor instances using this profile or file. The game
   never automatically removes a lock left by an interrupted process.
2. The on-screen message names the empty `.write-lock`, `.sb-lock-<hash>`, or
   `.roster-write-lock` directory. Do not remove any `.backup` or `.tmp-*`
   files (long target names use short `.sb-tmp-*` artifacts). If the original file is missing, preserve all artifacts and restore
   the known matching `.backup` to the original name first; if there are
   several candidates or the original is present, do not overwrite it by
   guesswork.
3. Only after confirming no instance still holds the lock and the original is
   safe, remove the named **empty lock directory**, then retry the save.

The test-owned child-process checks exercise a partial temporary write and a
simulated moved-backup state. They do not prove power-loss behaviour or every
documented Win32 failure. An isolated debug minimal export was checked with
and without the DLL; the complete game export remains a package-8 task.
