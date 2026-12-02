cmake_minimum_required(VERSION 3.21)
project(yunagi-apps LANGUAGES CXX)

# Each app also builds on its own from its folder
option(BUILD_KAKU "Kaku, the text editor" ON)
option(BUILD_KAZU "Kazu, the calculator" ON)
option(BUILD_UTSU "Utsu, the screenshot tool (Hyprland)" ON)

if(BUILD_KAKU)
    add_subdirectory(kaku)
endif()
if(BUILD_KAZU)
    add_subdirectory(kazu)
endif()
if(BUILD_UTSU)
    add_subdirectory(utsu)
endif()
