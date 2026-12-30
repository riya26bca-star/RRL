cmake_minimum_required(VERSION 3.22.1)
project(electricity_log LANGUAGES CXX)

add_library(electricity_log SHARED native_core.cpp)
target_compile_features(electricity_log PRIVATE cxx_std_17)
target_compile_options(electricity_log PRIVATE -Wall -Wextra -Werror)
