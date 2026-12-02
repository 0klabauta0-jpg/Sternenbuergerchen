#include "native_file_exchange.h"
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
using namespace godot;
static void initialize_file_io(ModuleInitializationLevel level) {
    if (level == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(NativeFileExchange);
}
static void terminate_file_io(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT native_file_io_init(
    GDExtensionInterfaceGetProcAddress proc, GDExtensionClassLibraryPtr library,
    GDExtensionInitialization *initialization) {
    GDExtensionBinding::InitObject init(proc, library, initialization);
    init.register_initializer(initialize_file_io);
    init.register_terminator(terminate_file_io);
    init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init.init();
}
