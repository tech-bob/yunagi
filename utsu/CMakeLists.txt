cmake_minimum_required(VERSION 3.21)
project(utsu LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Gui Qml Quick)
find_package(LayerShellQt REQUIRED)
qt_standard_project_setup(REQUIRES 6.5)

# QML at the module root, so it sees the C++ types
set_source_files_properties(src/Main.qml PROPERTIES QT_RESOURCE_ALIAS Main.qml)
set_source_files_properties(src/ToolButton.qml PROPERTIES QT_RESOURCE_ALIAS ToolButton.qml)
set_source_files_properties(src/Preview.qml PROPERTIES QT_RESOURCE_ALIAS Preview.qml)
set_source_files_properties(src/Panel.qml PROPERTIES QT_RESOURCE_ALIAS Panel.qml)

qt_add_executable(utsu src/main.cpp src/snap.cpp ../common/theme.cpp)
qt_add_qml_module(utsu
    URI Utsu
    QML_FILES src/Main.qml src/Panel.qml src/Preview.qml src/ToolButton.qml
    SOURCES src/snap.h ../common/theme.h
)
target_include_directories(utsu PRIVATE src ../common)
target_link_libraries(utsu PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick LayerShellQt::Interface)

install(TARGETS utsu RUNTIME DESTINATION bin)
