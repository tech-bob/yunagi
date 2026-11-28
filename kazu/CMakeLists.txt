cmake_minimum_required(VERSION 3.21)
project(kazu LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Gui Qml Quick QuickControls2)
qt_standard_project_setup(REQUIRES 6.5)

# QML at the module root, so it sees the C++ types
set_source_files_properties(src/Main.qml PROPERTIES QT_RESOURCE_ALIAS Main.qml)
set_source_files_properties(src/Key.qml PROPERTIES QT_RESOURCE_ALIAS Key.qml)

qt_add_executable(kazu src/main.cpp src/calc.cpp ../common/theme.cpp)
qt_add_qml_module(kazu
    URI Kazu
    QML_FILES src/Main.qml src/Key.qml
    SOURCES src/calc.h ../common/theme.h
)
target_include_directories(kazu PRIVATE src ../common)
target_link_libraries(kazu PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2)

install(TARGETS kazu RUNTIME DESTINATION bin)
