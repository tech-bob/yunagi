cmake_minimum_required(VERSION 3.21)
project(yunagi-edit LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Gui Qml Quick QuickControls2)
qt_standard_project_setup(REQUIRES 6.5)

# QML at the module root, so it sees the C++ types
set_source_files_properties(src/Main.qml PROPERTIES QT_RESOURCE_ALIAS Main.qml)
set_source_files_properties(src/Bar.qml PROPERTIES QT_RESOURCE_ALIAS Bar.qml)
set_source_files_properties(src/Editor.qml PROPERTIES QT_RESOURCE_ALIAS Editor.qml)
set_source_files_properties(src/Chip.qml PROPERTIES QT_RESOURCE_ALIAS Chip.qml)

qt_add_executable(yunagi-edit src/main.cpp src/app.cpp src/document.cpp src/theme.cpp src/highlighter.cpp)
qt_add_qml_module(yunagi-edit
    URI YunagiEdit
    QML_FILES src/Main.qml src/Editor.qml src/Bar.qml src/Chip.qml
    SOURCES src/app.h src/document.h src/theme.h src/highlighter.h
)
target_include_directories(yunagi-edit PRIVATE src)
target_link_libraries(yunagi-edit PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2)

install(TARGETS yunagi-edit RUNTIME DESTINATION bin)
