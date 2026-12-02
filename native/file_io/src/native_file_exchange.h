#ifndef NATIVE_FILE_EXCHANGE_H
#define NATIVE_FILE_EXCHANGE_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>

namespace godot {
class NativeFileExchange : public RefCounted {
    GDCLASS(NativeFileExchange, RefCounted)
protected:
    static void _bind_methods();
public:
    Dictionary replace_file(const String &source, const String &target, const String &backup);
    bool restore_backup_if_missing(const String &target, const String &backup);
    String windows_extended_path(const String &path) const;
};
}
#endif
