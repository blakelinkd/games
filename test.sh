#!/bin/bash
# WasteLegacy Test Runner Script
# Convenient wrapper for running all our test suites

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m' # No Color

# Print header
echo -e "${PURPLE}================================${NC}"
echo -e "${PURPLE}  WasteLegacy Test Suite Runner${NC}"
echo -e "${PURPLE}================================${NC}"
echo

# Function to run a test suite
run_test_suite() {
    local suite_name=$1
    local description=$2

    echo -e "${BLUE}Running $description...${NC}"
    if ./build/test_runner "$suite_name"; then
        echo -e "${GREEN}✓ $description PASSED${NC}"
        return 0
    else
        echo -e "${RED}✗ $description FAILED${NC}"
        return 1
    fi
}

# Build tests first
echo -e "${YELLOW}Building test suite...${NC}"
if make test > /dev/null 2>&1; then
    echo -e "${GREEN}✓ Build successful${NC}"
else
    echo -e "${RED}✗ Build failed${NC}"
    exit 1
fi

echo

# Check if specific test suite requested
if [ $# -eq 1 ]; then
    case $1 in
        "memory")
            run_test_suite "memory" "Memory Management Tests"
            ;;
        "graphics")
            run_test_suite "graphics" "Graphics System Tests"
            ;;
        "keyboard")
            run_test_suite "keyboard" "Keyboard Input Tests"
            ;;
        "game")
            run_test_suite "game" "Game Logic Tests"
            ;;
        "system")
            run_test_suite "system" "System Integration Tests"
            ;;
        "performance")
            run_test_suite "performance" "Performance Tests"
            ;;
        "all")
            echo -e "${YELLOW}Running all test suites...${NC}"
            ./build/test_runner
            ;;
        *)
            echo -e "${RED}Unknown test suite: $1${NC}"
            echo "Available test suites: memory, graphics, keyboard, game, system, performance, all"
            exit 1
            ;;
    esac
else
    # Run all tests by default
    echo -e "${YELLOW}Running all test suites...${NC}"
    ./build/test_runner
fi

echo
echo -e "${PURPLE}Test run complete!${NC}"