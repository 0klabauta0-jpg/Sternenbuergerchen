#include "native_file_exchange.h"
#include <godot_cpp/core/class_db.hpp>
#include <windows.h>

using namespace godot;

void NativeFileExchange::_bind_methods() {
    ClassDB::bind_method(D_METHOD("replace_file", "source", "target", "backup"), &NativeFileExchange::replace_file);
    ClassDB::bind_method(D_METHOD("restore_backup_if_missing", "target", "backup"), &NativeFileExchange::restore_backup_if_missing);
    ClassDB::bind_method(D_METHOD("windows_extended_path", "path"), &NativeFileExchange::windows_extended_path);
}

String NativeFileExchange::windows_extended_path(const String &path) const {
    const String windows = path.replace("/", "\\");
    if (windows.begins_with("\\\\?\\")) return windows;
    if (windows.begins_with("\\\\.\\")) return String();
    if (windows.begins_with("\\\\")) return String("\\\\?\\UNC\\") + windows.substr(2);
    if (windows.length() >= 3 && windows[1] == ':' && windows[2] == '\\') return String("\\\\?\\") + windows;
    return String();
}

bool NativeFileExchange::restore_backup_if_missing(const String &target, const String &backup) {
	const String target_path = windows_extended_path(target);
	const String backup_path = windows_extended_path(backup);
	if (target_path.is_empty() || backup_path.is_empty()) return false;
	const Char16String target16 = target_path.utf16();
	const Char16String backup16 = backup_path.utf16();
    const wchar_t *dst = reinterpret_cast<const wchar_t *>(target16.get_data());
    const wchar_t *bak = reinterpret_cast<const wchar_t *>(backup16.get_data());
    if (GetFileAttributesW(bak) == INVALID_FILE_ATTRIBUTES) return false;
    if (GetFileAttributesW(dst) != INVALID_FILE_ATTRIBUTES) return false;
    // MoveFileEx without REPLACE_EXISTING also rejects a concurrent creator.
    return MoveFileExW(bak, dst, MOVEFILE_WRITE_THROUGH) != 0;
}

Dictionary NativeFileExchange::replace_file(const String &source, const String &target, const String &backup) {
    const String source_path = windows_extended_path(source);
    const String target_path = windows_extended_path(target);
    const String backup_path = windows_extended_path(backup);
    if (source_path.is_empty() || target_path.is_empty() || backup_path.is_empty()) {
        Dictionary invalid;
        invalid["ok"] = false;
        invalid["win32_error"] = ERROR_INVALID_NAME;
        return invalid;
    }
    const Char16String source16 = source_path.utf16();
    const Char16String target16 = target_path.utf16();
    const Char16String backup16 = backup_path.utf16();
    const wchar_t *src = reinterpret_cast<const wchar_t *>(source16.get_data());
    const wchar_t *dst = reinterpret_cast<const wchar_t *>(target16.get_data());
    const wchar_t *bak = reinterpret_cast<const wchar_t *>(backup16.get_data());
    Dictionary result;
    result["ok"] = false;
    result["backup_path"] = backup;
    const DWORD backup_attributes = GetFileAttributesW(bak);
    const DWORD backup_lookup_error = backup_attributes == INVALID_FILE_ATTRIBUTES ? GetLastError() : ERROR_SUCCESS;
    if (backup_attributes != INVALID_FILE_ATTRIBUTES) {
        result["win32_error"] = ERROR_FILE_EXISTS;
        return result;
    }
    if (backup_lookup_error != ERROR_FILE_NOT_FOUND && backup_lookup_error != ERROR_PATH_NOT_FOUND) {
        result["win32_error"] = static_cast<int64_t>(backup_lookup_error);
        return result;
    }
    const DWORD attributes = GetFileAttributesW(dst);
    const DWORD lookup_error = attributes == INVALID_FILE_ATTRIBUTES ? GetLastError() : ERROR_SUCCESS;
    BOOL exchanged = FALSE;
    if (attributes != INVALID_FILE_ATTRIBUTES) {
        // Backup is essential: documented failure 1177 may move the old name.
        exchanged = ReplaceFileW(dst, src, bak, 0, nullptr, nullptr);
    } else if (lookup_error == ERROR_FILE_NOT_FOUND || lookup_error == ERROR_PATH_NOT_FOUND) {
        // No REPLACE_EXISTING: a concurrent creator must not be overwritten.
        exchanged = MoveFileExW(src, dst, MOVEFILE_WRITE_THROUGH);
    } else {
        result["win32_error"] = static_cast<int64_t>(lookup_error);
        return result;
    }
    if (exchanged) {
        result["ok"] = true;
        result["win32_error"] = 0;
        if (GetFileAttributesW(bak) != INVALID_FILE_ATTRIBUTES && !DeleteFileW(bak)) {
            result["backup_retained"] = true;
        }
        return result;
    }
    const DWORD exchange_error = GetLastError();
    const bool backup_exists = GetFileAttributesW(bak) != INVALID_FILE_ATTRIBUTES;
    const bool restored = backup_exists && restore_backup_if_missing(target, backup);
    result["win32_error"] = static_cast<int64_t>(exchange_error);
    result["restored"] = restored;
    result["backup_retained"] = GetFileAttributesW(bak) != INVALID_FILE_ATTRIBUTES;
    result["target_present"] = GetFileAttributesW(dst) != INVALID_FILE_ATTRIBUTES;
    return result;
}
