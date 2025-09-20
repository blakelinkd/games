# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

*"The idea that I can be presented with a problem, set out to logically solve it with the tools at hand, and wind up with a program that could not be legally used because someone else followed the same logical steps some years ago and filed for a patent on it is horrifying." - John Carmack*

## Project Overview

**WasteLegacy** - A bootable roguelike RPG written in pure assembly language, inspired by classic Wasteland. This is a complete game that boots directly from USB/floppy without requiring a host OS.

**Key Project Files:**
- `SPEC.md` - Complete technical specification and game design document
- `todo.csv` - Detailed project tracking with phases, tasks, and dependencies
- `Makefile` - Build system for assembly code, testing, and QEMU emulation

**Always keep SPEC.md and todo.csv updated** as the project evolves. When implementing new features or making architectural changes, update the specification. When completing tasks or adding new requirements, update the CSV tracker.

## Philosophy: The Carmack Approach

Code like John Carmack. This means:

- **Performance is paramount**: Every cycle matters. Write tight, efficient assembly code.
- **Understand the hardware**: Know your target platform intimately. CPU architecture, memory layout, instruction timing.
- **Iterative development**: Build quickly, test frequently, optimize relentlessly.
- **Clean abstractions**: Even in assembly, maintain clear separation of concerns.
- **Data-driven design**: Let data structures drive your algorithms, not the other way around.

## Development Commands

### Building Games
```bash
# Assemble and link (NASM + LD for Linux x86-64)
nasm -f elf64 game.asm -o game.o
ld game.o -o game

# With debugging symbols
nasm -f elf64 -g -F dwarf game.asm -o game.o
ld game.o -o game

# Build with Makefile (preferred)
make
make debug
make clean
```

### Testing
```bash
# Compile and run C tests
gcc -o test_runner test_runner.c -std=c99
./test_runner

# Run all tests
make test

# Run specific test
./test_runner <test_name>
```

### Debugging
```bash
# GDB with assembly
gdb ./game
(gdb) layout asm
(gdb) layout regs

# Objdump for disassembly
objdump -d game
```

## Architecture Principles

### Memory Management
- **Stack discipline**: Maintain proper stack frame discipline. Push/pop in correct order.
- **Register allocation**: Treat registers as precious resources. Plan register usage before coding.
- **Memory alignment**: Respect alignment requirements for optimal performance.

### Code Organization
- **Function prologue/epilogue**: Consistent entry/exit patterns for all functions.
- **Calling conventions**: Follow System V ABI for Linux x86-64.
- **Modular design**: Separate rendering, input, game logic, and system interface.

### Performance Optimization
- **Branch prediction**: Structure conditionals to favor the common case.
- **Cache locality**: Keep related data together. Process data in cache-friendly patterns.
- **Instruction selection**: Use the most efficient instruction for each operation.

## Game Development Structure

```
/
├── src/
│   ├── game.asm          # Main game loop and entry point
│   ├── render.asm        # Rendering subsystem
│   ├── input.asm         # Input handling
│   ├── physics.asm       # Game physics/logic
│   └── system.asm        # System calls and OS interface
├── tests/
│   ├── test_runner.c     # C-based test framework
│   ├── test_physics.c    # Physics system tests
│   └── test_render.c     # Rendering tests
├── assets/               # Game assets (if any)
├── docs/                 # Game specification and design docs
└── Makefile
```

## Testing Philosophy

Write tests in C to verify assembly code behavior. This provides:
- **Higher-level abstractions**: Easier to express complex test scenarios
- **Standard library access**: File I/O, string manipulation, assertions
- **Integration testing**: Can call assembly functions and verify results
- **Continuous validation**: Automated testing of core game mechanics

### Test Interface Pattern
```c
// External assembly functions
extern int game_function(int param1, int param2);

// Test wrapper
void test_game_function() {
    int result = game_function(10, 20);
    assert(result == expected_value);
}
```

## Platform Specifics (Linux x86-64)

### System Calls
- Use `syscall` instruction with proper register setup
- RAX = syscall number, RDI/RSI/RDX/R10/R8/R9 = parameters
- Preserve caller-saved registers across syscalls

### Calling Convention
- Integer arguments: RDI, RSI, RDX, RCX, R8, R9
- Return value: RAX (RDX for 128-bit)
- Caller-saved: RAX, RCX, RDX, RSI, RDI, R8-R11
- Callee-saved: RBX, RSP, RBP, R12-R15

### Memory Layout
- Code starts at 0x400000
- Stack grows downward from high memory
- Heap managed via brk/mmap syscalls

## Carmack's Laws of Game Development

1. **"Plan for performance from day one"** - Don't optimize prematurely, but design with performance in mind.
2. **"The best optimization is not doing the work at all"** - Eliminate unnecessary computations.
3. **"Profile, don't guess"** - Measure before optimizing.
4. **"Simple is fast"** - Complex algorithms often perform worse than simple ones in practice.
5. **"Know your data"** - Understand your data access patterns and optimize for them.

## Important Development Notes

**NEVER attempt sudo/root commands** - If a command requires elevated privileges, inform the user and ask them to run it manually. Claude Code should never attempt sudo operations.

Remember: We're not just writing code, we're crafting digital experiences that push hardware to its limits.