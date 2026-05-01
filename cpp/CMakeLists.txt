cmake_minimum_required(VERSION 3.20)
project(prts-inference VERSION 0.1.0 LANGUAGES CXX C)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# ONNX Runtime
find_package(ONNXRuntime QUIET)
if(NOT ONNXRuntime_FOUND)
    message(STATUS "ONNX Runtime not found; inference engine will be built without it")
endif()

# Library
add_library(prts_inference STATIC
    src/inference.cpp
    src/embedder.cpp
)

target_include_directories(prts_inference PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}/include
)

if(ONNXRuntime_FOUND)
    target_link_libraries(prts_inference PUBLIC ONNXRuntime::ONNXRuntime)
    target_compile_definitions(prts_inference PRIVATE HAS_ONNX=1)
endif()

# Tests
enable_testing()
add_executable(test_inference tests/test_inference.cpp)
target_link_libraries(test_inference prts_inference)
add_test(NAME InferenceTest COMMAND test_inference)
