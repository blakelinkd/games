# Bootable Roguelike RPG - Technical Specification

## Project Codename: "WasteLegacy"

*"A bootable assembly language roguelike RPG inspired by classic Wasteland, designed to run without a host OS"*

## Core Vision

Create a complete bootable RPG that demonstrates the raw power of assembly language programming while delivering a compelling Wasteland-style experience. The game will boot directly from USB/floppy and showcase what's possible when you have complete control over the hardware.

## Technical Architecture

### Boot Environment
- **Target Platform**: x86-64 PC (UEFI/Legacy BIOS compatible)
- **Bootable Format**: Bootable USB image (ISO hybrid format)
- **Memory Model**: Real mode → Protected mode → Long mode transition
- **Size Constraint**: ≤ 1.44MB (floppy disk era constraint for classic feel)
- **Testing Platform**: QEMU emulator with KVM acceleration

### Hardware Requirements
- **Minimum RAM**: 4MB (targeting 386+ era compatibility)
- **Graphics**: VGA/SVGA compatible (VESA BIOS Extensions)
- **Audio**: PC Speaker + Sound Blaster compatible
- **Storage**: USB/Floppy drive for booting
- **Input**: PS/2 Keyboard support

## Graphics Engine

### Display Modes
- **Primary Target**: 640x480x256 (VGA Mode 13h enhanced)
- **Alternative**: 320x200x256 (Mode 13h) for performance
- **Fallback**: 80x25 text mode for ultra-compatibility
- **Color Palette**: 256-color optimized palette for dungeon environments

### Rendering System
- **Tile-based**: 32x32 pixel tiles for detailed character and terrain graphics
- **Screen Coverage**: 10x6 tiles visible (320x200 screen)
- **Viewport**: Scrolling camera following player with smooth tile transitions
- **Layers**: Background tiles, entity sprites, UI overlay, effects
- **Double buffering**: Smooth animation and screen updates via VGA back buffer
- **Sprite system**: 32x32 character, NPC, item, and terrain sprites with transparency
- **Memory allocation**: ~1KB per tile, ~60KB for visible screen tiles
- **Animation support**: Multi-frame sprites for character movement and effects

## Audio System

### Sound Architecture
- **Primary**: PC Speaker (always available)
- **Enhanced**: Sound Blaster 16 compatibility
- **Music Format**: MOD/S3M tracker modules (compressed)
- **SFX Format**: Raw PCM samples (8-bit, 11kHz)
- **Audio Memory**: 64KB dedicated audio buffer

### Audio Features
- **Background Music**: Atmospheric dungeon tracks
- **Sound Effects**: Footsteps, combat, ambient sounds
- **Audio Cues**: UI feedback, notifications
- **Dynamic Audio**: Context-sensitive music and effects

## Game Engine Architecture

### Core Systems
1. **Boot Loader**: UEFI/BIOS initialization and hardware detection
2. **Memory Manager**: Heap allocation and garbage collection
3. **Graphics Engine**: VGA programming and sprite rendering
4. **Input System**: Keyboard handling and command processing
5. **Audio Engine**: Sound mixing and playback
6. **Game State**: Save/load system using USB storage
7. **Level System**: Dynamic level loading and management

### Data Structures
- **World Data**: Compressed level files (custom format)
- **Entity System**: NPCs, items, enemies as structured data
- **Dialogue Trees**: Branching conversation system
- **Quest System**: State machine for quest progression
- **Inventory**: Dynamic item management with stats

## Gameplay Features

### Core RPG Mechanics
- **Character Stats**: Strength, Agility, Intelligence, Health, Mana
- **Experience System**: Level progression with skill points
- **Combat System**: Turn-based tactical combat
- **Inventory Management**: Equipment, consumables, quest items
- **Character Classes**: Warrior, Rogue, Mage archetypes

### World Design
- **Overworld Map**: Connected regions with travel system
- **Dungeon Exploration**: Multi-level underground complexes
- **Settlement Areas**: Towns with NPCs, shops, services
- **Environmental Hazards**: Traps, radiation zones, locked doors

### Interactive Elements
- **NPCs**: Merchants, quest givers, companions
- **Dialogue System**: Text-based conversations with choices
- **Quest System**: Main story + side quests with branching paths
- **Shops**: Buy/sell equipment and supplies
- **Lockpicking**: Skill-based lock mechanisms
- **Container Search**: Loot boxes, corpses, hidden caches

### Level Editor Integration
- **File Format**: Custom binary format for level data
- **External Editor**: Companion tool for level creation
- **Hot Loading**: Real-time level updates during development
- **Modding Support**: Documented format for community levels

## File System Organization

### Boot Structure
```
/boot/
├── bootloader.asm        # UEFI/BIOS boot code
├── kernel.asm           # Main game kernel
└── stage2.asm           # Protected mode transition

/engine/
├── graphics/            # VGA/SVGA display drivers
├── audio/              # Sound system
├── input/              # Keyboard/mouse handling
├── memory/             # Memory management
└── filesystem/         # Storage access

/game/
├── world/              # Game logic and world state
├── entities/           # NPCs, enemies, items
├── dialogue/           # Conversation system
├── combat/             # Battle mechanics
└── ui/                 # User interface

/assets/
├── levels/             # Level data files
├── sprites/            # Graphics assets
├── audio/              # Music and sound effects
└── fonts/              # Bitmap fonts
```

## Development Workflow

### Build System
- **Assembler**: NASM for x86-64 assembly
- **Linker**: Custom linking for bootable format
- **Testing**: QEMU emulator with automated test scripts
- **Assets**: Custom tools for sprite/audio conversion
- **Version Control**: Git with binary asset management

### Testing Strategy
- **Unit Tests**: C framework testing assembly functions
- **Integration Tests**: Full game system tests
- **Hardware Tests**: Real hardware validation
- **Performance Tests**: FPS and memory usage monitoring
- **Regression Tests**: Automated compatibility testing

## Performance Targets

### Optimization Goals
- **Frame Rate**: 30+ FPS in 640x480 mode
- **Boot Time**: <5 seconds from power-on to game
- **Memory Usage**: <2MB total runtime footprint
- **Audio Latency**: <50ms for sound effects
- **Load Times**: <1 second for level transitions

### Code Quality Metrics
- **Assembly Efficiency**: Minimal instruction cycles per operation
- **Memory Layout**: Cache-friendly data structures
- **Code Size**: Aggressive optimization for space constraints
- **Maintainability**: Well-documented and modular assembly code

## Technical Innovations

### Assembly Optimizations
- **Hand-tuned Graphics**: Direct VGA register manipulation
- **Custom Memory Allocator**: Fast allocation for game objects
- **Interrupt Handlers**: Low-latency input and timing
- **SIMD Instructions**: Vector math for graphics operations
- **Branch Prediction**: Optimized control flow patterns

### Engine Features
- **Dynamic Loading**: Stream levels and sprite data from storage
- **Compression**: Runtime decompression of tile and sprite assets
- **Sprite Cache**: Intelligent caching of frequently used 32x32 tiles
- **Scripting**: Lightweight scripting for NPCs/quests
- **Save System**: Compact save game format
- **Modular Audio**: Pluggable audio driver system
- **Tile Animation**: Frame-based animation system for water, fire, NPCs

## Risk Mitigation

### Technical Challenges
- **Hardware Compatibility**: Extensive testing on various systems
- **Size Constraints**: Aggressive optimization and compression
- **Development Complexity**: Modular design and comprehensive testing
- **Performance Issues**: Profiling and iterative optimization
- **Boot Compatibility**: Multiple boot loader implementations

### Contingency Plans
- **Fallback Graphics**: Text mode for incompatible hardware
- **Simplified Audio**: PC Speaker-only mode
- **Reduced Features**: Core gameplay prioritized over polish
- **External Tools**: Level editor as separate development tool

## Success Criteria

### Functional Requirements
- ✅ Boots successfully on real hardware
- ✅ Complete RPG gameplay loop (exploration → combat → progression)
- ✅ Save/load functionality
- ✅ Audio and visual feedback
- ✅ Modifiable levels through external files

### Technical Requirements
- ✅ Pure assembly implementation (no C dependencies in runtime)
- ✅ Fits within size constraints
- ✅ Maintains 30+ FPS performance
- ✅ Comprehensive C-based unit test coverage
- ✅ QEMU emulation compatibility

This specification represents our commitment to pushing the boundaries of what's possible with assembly language game development while creating a genuinely enjoyable gaming experience that honors the classic RPG tradition.