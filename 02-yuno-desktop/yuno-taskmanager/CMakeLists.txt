cmake_minimum_required(VERSION 3.16)
project(yuno-taskmanager LANGUAGES CXX)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets)
add_executable(yuno-taskmanager main.cpp monitor.cpp performance.cpp)
target_compile_features(yuno-taskmanager PRIVATE cxx_std_17)
target_link_libraries(yuno-taskmanager PRIVATE Qt6::Core Qt6::Gui Qt6::Widgets)

install(TARGETS yuno-taskmanager RUNTIME DESTINATION bin)
install(FILES org.yuno.taskmanager.desktop DESTINATION share/applications)
