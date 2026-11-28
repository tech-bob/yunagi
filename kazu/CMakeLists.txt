cmake_minimum_required(VERSION 3.21)
project(yunagi-calc LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Gui Qml Quick QuickControls2)
qt_standard_project_setup(REQUIRES 6.5)

# QML at the module root, so it sees the C++ types
set_source_files_properties(src/Main.qml PROPERTIES QT_RESOURCE_ALIAS Main.qml)
set_source_files_properties(src/Key.qml PROPERTIES QT_RESOURCE_ALIAS Key.qml)

qt_add_executable(yunagi-calc src/main.cpp src/calc.cpp src/theme.cpp)
qt_add_qml_module(yunagi-calc
    URI YunagiCalc
    QML_FILES src/Main.qml src/Key.qml
    SOURCES src/calc.h src/theme.h
)
target_include_directories(yunagi-calc PRIVATE src)
target_link_libraries(yunagi-calc PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2)

install(TARGETS yunagi-calc RUNTIME DESTINATION bin)
