cmake_minimum_required(VERSION 3.16)
project(yuno-diskmanager LANGUAGES CXX)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets)
add_executable(yuno-diskmanager main.cpp)
target_compile_features(yuno-diskmanager PRIVATE cxx_std_17)
target_link_libraries(yuno-diskmanager PRIVATE Qt6::Core Qt6::Gui Qt6::Widgets)

install(TARGETS yuno-diskmanager RUNTIME DESTINATION bin)
install(FILES org.yuno.diskmanager.desktop DESTINATION share/applications)
