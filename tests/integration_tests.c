/*
 * WasteLegacy Integration Test Suite
 * "Integration tests catch the bugs that unit tests miss" - John Carmack
 *
 * These tests verify that systems work together correctly in real game scenarios.
 * Unlike unit tests, these actually initialize game systems and test complete workflows.
 */

#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <assert.h>
#include <time.h>
#include <unistd.h>

/* Test framework macros */
#define TEST_ASSERT(condition, message) \
    do { \
        if (!(condition)) { \
            printf("FAIL: %s\n", message); \
            return 0; \
        } \
    } while(0)

#define RUN_TEST(test_func) \
    do { \
        printf("Running %s... ", #test_func); \
        fflush(stdout); \
        if (test_func()) { \
            printf("PASS\n"); \
            tests_passed++; \
        } else { \
            printf("FAIL\n"); \
            tests_failed++; \
        } \
        total_tests++; \
    } while(0)

/* External assembly function declarations */
extern int vga_init(void);
extern void vga_set_mode(int mode);
extern void vga_plot_pixel(int x, int y, int color);
extern void vga_clear_screen(int color);
extern void vga_flip_buffer(void);

extern int sprite_init(void);
extern void* sprite_create(int width, int height, int frame_count, int transparent_color);
extern void sprite_set_pixel(void* sprite_data, int x, int y, int color);
extern int sprite_get_pixel(void* sprite_data, int x, int y);
extern void sprite_blit(void* sprite_data, int x, int y);
extern void sprite_blit_transparent(void* sprite_data, int x, int y, int transparent_color);
extern void sprite_animate(void* sprite_data, int frame);
extern void sprite_get_stats(void* stats_buffer);

extern int keyboard_init(void);
extern int game_init(void);
extern void game_update(void);
extern void game_render(void);
extern void game_shutdown(void);

/* Global test counters */
static int total_tests = 0;
static int tests_passed = 0;
static int tests_failed = 0;

/* VGA functions are now provided by the real assembly implementation */

/* Helper function to create a test sprite with a simple pattern */
void* create_test_sprite(int pattern_type) {
    void* sprite = sprite_create(32, 32, 1, 0);
    if (!sprite) return NULL;

    switch (pattern_type) {
        case 0: /* Solid color */
            for (int y = 0; y < 32; y++) {
                for (int x = 0; x < 32; x++) {
                    sprite_set_pixel(sprite, x, y, 255); /* White */
                }
            }
            break;

        case 1: /* Diagonal stripes */
            for (int y = 0; y < 32; y++) {
                for (int x = 0; x < 32; x++) {
                    int color = ((x + y) % 4 == 0) ? 255 : 0;
                    sprite_set_pixel(sprite, x, y, color);
                }
            }
            break;

        case 2: /* Border pattern */
            for (int y = 0; y < 32; y++) {
                for (int x = 0; x < 32; x++) {
                    if (x == 0 || x == 31 || y == 0 || y == 31) {
                        sprite_set_pixel(sprite, x, y, 255); /* White border */
                    } else {
                        sprite_set_pixel(sprite, x, y, 128); /* Gray interior */
                    }
                }
            }
            break;

        case 3: /* Checkerboard */
            for (int y = 0; y < 32; y++) {
                for (int x = 0; x < 32; x++) {
                    int color = ((x/4 + y/4) % 2) ? 255 : 64;
                    sprite_set_pixel(sprite, x, y, color);
                }
            }
            break;
    }

    return sprite;
}

/* Verify sprite buffer integrity */
int verify_sprite_pattern(void* sprite, int pattern_type) {
    for (int y = 0; y < 32; y++) {
        for (int x = 0; x < 32; x++) {
            int expected_color = 0;
            int actual_color = sprite_get_pixel(sprite, x, y);

            switch (pattern_type) {
                case 0: /* Solid color */
                    expected_color = 255;
                    break;
                case 1: /* Diagonal stripes */
                    expected_color = ((x + y) % 4 == 0) ? 255 : 0;
                    break;
                case 2: /* Border pattern */
                    if (x == 0 || x == 31 || y == 0 || y == 31) {
                        expected_color = 255;
                    } else {
                        expected_color = 128;
                    }
                    break;
                case 3: /* Checkerboard */
                    expected_color = ((x/4 + y/4) % 2) ? 255 : 64;
                    break;
            }

            if (actual_color != expected_color) {
                return 0; /* Pattern verification failed */
            }
        }
    }
    return 1; /* Pattern verified */
}

/* Integration Tests */

/* Test 1: Full Graphics Pipeline Integration */
int test_graphics_pipeline_integration() {
    /* Initialize graphics system */
    TEST_ASSERT(vga_init() == 1, "VGA initialization should succeed");

    /* Test that we can set graphics mode */
    vga_set_mode(13); /* Mode 13h: 320x200x256 */

    /* Clear screen to known state */
    vga_clear_screen(0);

    /* Test pixel plotting works */
    vga_plot_pixel(100, 100, 255);
    vga_plot_pixel(200, 150, 128);

    /* Buffer flip should not crash */
    vga_flip_buffer();

    return 1;
}

/* Test 2: Sprite Rendering Integration */
int test_sprite_rendering_integration() {
    /* Initialize sprite system */
    TEST_ASSERT(sprite_init() == 1, "Sprite system should initialize");

    /* Create test sprite */
    void* sprite = create_test_sprite(1); /* Diagonal stripes */
    TEST_ASSERT(sprite != NULL, "Test sprite creation should succeed");

    /* Verify sprite pattern is correct */
    TEST_ASSERT(verify_sprite_pattern(sprite, 1), "Sprite pattern should be correct");

    /* Test sprite blitting (should not crash) */
    sprite_blit(sprite, 50, 50);
    sprite_blit(sprite, 100, 100);
    sprite_blit(sprite, 200, 150);

    /* Test transparent blitting */
    sprite_blit_transparent(sprite, 150, 75, 0); /* Black is transparent */

    return 1;
}

/* Test 3: Multiple Sprite Rendering */
int test_multiple_sprite_rendering() {
    /* Create multiple different sprites */
    void* sprite1 = create_test_sprite(0); /* Solid */
    void* sprite2 = create_test_sprite(1); /* Diagonal */
    void* sprite3 = create_test_sprite(2); /* Border */
    void* sprite4 = create_test_sprite(3); /* Checkerboard */

    TEST_ASSERT(sprite1 && sprite2 && sprite3 && sprite4,
                "All test sprites should be created");

    /* Clear screen */
    vga_clear_screen(32); /* Dark gray background */

    /* Render sprites at different positions */
    sprite_blit(sprite1, 10, 10);
    sprite_blit(sprite2, 60, 10);
    sprite_blit(sprite3, 110, 10);
    sprite_blit(sprite4, 160, 10);

    /* Render second row with transparency */
    sprite_blit_transparent(sprite1, 10, 60, 0);
    sprite_blit_transparent(sprite2, 60, 60, 0);
    sprite_blit_transparent(sprite3, 110, 60, 0);
    sprite_blit_transparent(sprite4, 160, 60, 0);

    /* Flip buffer to make changes visible */
    vga_flip_buffer();

    return 1;
}

/* Test 4: Game Loop Integration */
int test_game_loop_integration() {
    /* Initialize all game systems */
    TEST_ASSERT(game_init() == 1, "Game initialization should succeed");

    /* Create a player sprite */
    void* player_sprite = create_test_sprite(2); /* Border pattern for visibility */
    TEST_ASSERT(player_sprite != NULL, "Player sprite creation should succeed");

    /* Simulate several game frames */
    for (int frame = 0; frame < 10; frame++) {
        /* Clear screen */
        vga_clear_screen(16); /* Dark blue background */

        /* Update game state */
        game_update();

        /* Render player sprite at different positions (simulate movement) */
        int player_x = 50 + frame * 5;
        int player_y = 100 + (frame % 3) * 10;
        sprite_blit(player_sprite, player_x, player_y);

        /* Render game */
        game_render();

        /* Flip buffer */
        vga_flip_buffer();

        /* Small delay to simulate frame timing */
        usleep(1000); /* 1ms delay */
    }

    game_shutdown();
    return 1;
}

/* Test 5: Sprite Animation Integration */
int test_sprite_animation_integration() {
    /* Create animated sprite (4 frames) */
    void* animated_sprite = sprite_create(32, 32, 4, 0);
    TEST_ASSERT(animated_sprite != NULL, "Animated sprite should be created");

    /* Test animation frame switching */
    for (int frame = 0; frame < 4; frame++) {
        sprite_animate(animated_sprite, frame);

        /* Render animated sprite */
        vga_clear_screen(8); /* Dark background */
        sprite_blit(animated_sprite, 100, 100);
        vga_flip_buffer();

        usleep(5000); /* 5ms delay between frames */
    }

    return 1;
}

/* Test 6: Performance Integration Test */
int test_performance_integration() {
    /* Create performance test sprite */
    void* perf_sprite = create_test_sprite(3); /* Checkerboard */
    TEST_ASSERT(perf_sprite != NULL, "Performance sprite should be created");

    /* Measure rendering performance */
    clock_t start = clock();

    /* Render many sprites */
    for (int i = 0; i < 100; i++) {
        vga_clear_screen(0);

        /* Render sprites in a grid pattern */
        for (int y = 0; y < 6; y++) {
            for (int x = 0; x < 10; x++) {
                if (x * 32 < 320 && y * 32 < 200) {
                    sprite_blit(perf_sprite, x * 32, y * 32);
                }
            }
        }

        vga_flip_buffer();
    }

    clock_t end = clock();
    double cpu_time = ((double)(end - start)) / CLOCKS_PER_SEC;

    printf("\n    Performance: 100 frames with 60 sprites each in %.6f seconds", cpu_time);

    /* Performance should be reasonable (less than 1 second for this test) */
    TEST_ASSERT(cpu_time < 1.0, "Performance should be acceptable");

    return 1;
}

/* Test 7: Memory Integration Test */
int test_memory_integration() {
    /* Test sprite memory management under load */
    void* sprites[10];

    /* Create multiple sprites */
    for (int i = 0; i < 10; i++) {
        sprites[i] = create_test_sprite(i % 4);
        TEST_ASSERT(sprites[i] != NULL, "Sprite creation should not fail under load");
    }

    /* Use all sprites in rendering */
    vga_clear_screen(0);
    for (int i = 0; i < 10; i++) {
        sprite_blit(sprites[i], (i % 5) * 64, (i / 5) * 64);
    }
    vga_flip_buffer();

    /* Get sprite system statistics */
    uint64_t stats[4];
    sprite_get_stats(stats);

    printf("\n    Sprite Stats: Created=%lu, Blits=%lu, Pixels=%lu",
           stats[0], stats[1], stats[2]);

    /* Verify statistics make sense */
    TEST_ASSERT(stats[0] > 0, "Should have created sprites");
    TEST_ASSERT(stats[1] > 0, "Should have performed blits");
    TEST_ASSERT(stats[2] > 0, "Should have drawn pixels");

    return 1;
}

/* Test 8: Boundary Condition Integration */
int test_boundary_integration() {
    void* sprite = create_test_sprite(0);
    TEST_ASSERT(sprite != NULL, "Boundary test sprite should be created");

    /* Test rendering at screen boundaries */
    vga_clear_screen(0);

    /* Top-left corner */
    sprite_blit(sprite, 0, 0);

    /* Top-right corner (partially off-screen) */
    sprite_blit(sprite, 320 - 16, 0); /* Half off-screen */

    /* Bottom-left corner (partially off-screen) */
    sprite_blit(sprite, 0, 200 - 16); /* Half off-screen */

    /* Completely off-screen (should not crash) */
    sprite_blit(sprite, 400, 300);
    sprite_blit(sprite, -50, -50);

    vga_flip_buffer();

    return 1;
}

/* Test suites */
void run_graphics_integration_tests() {
    printf("\n=== Graphics Integration Tests ===\n");
    RUN_TEST(test_graphics_pipeline_integration);
    RUN_TEST(test_sprite_rendering_integration);
    RUN_TEST(test_multiple_sprite_rendering);
}

void run_gameplay_integration_tests() {
    printf("\n=== Gameplay Integration Tests ===\n");
    RUN_TEST(test_game_loop_integration);
    RUN_TEST(test_sprite_animation_integration);
}

void run_performance_integration_tests() {
    printf("\n=== Performance Integration Tests ===\n");
    RUN_TEST(test_performance_integration);
    RUN_TEST(test_memory_integration);
}

void run_boundary_integration_tests() {
    printf("\n=== Boundary Integration Tests ===\n");
    RUN_TEST(test_boundary_integration);
}

/* Main test runner */
int main(int argc, char* argv[]) {
    printf("WasteLegacy Integration Test Suite v1.0\n");
    printf("\"Integration testing is where the rubber meets the road\" - John Carmack\n");
    printf("========================================\n");

    /* Initialize systems for testing */
    printf("Initializing test environment...\n");

    if (argc > 1) {
        /* Run specific test suite */
        if (strcmp(argv[1], "graphics") == 0) {
            run_graphics_integration_tests();
        } else if (strcmp(argv[1], "gameplay") == 0) {
            run_gameplay_integration_tests();
        } else if (strcmp(argv[1], "performance") == 0) {
            run_performance_integration_tests();
        } else if (strcmp(argv[1], "boundary") == 0) {
            run_boundary_integration_tests();
        } else {
            printf("Unknown test suite: %s\n", argv[1]);
            printf("Available suites: graphics, gameplay, performance, boundary\n");
            return 1;
        }
    } else {
        /* Run all tests */
        run_graphics_integration_tests();
        run_gameplay_integration_tests();
        run_performance_integration_tests();
        run_boundary_integration_tests();
    }

    printf("\n========================================\n");
    printf("Integration Test Results: %d/%d passed (%d failed)\n",
           tests_passed, total_tests, tests_failed);

    if (tests_failed == 0) {
        printf("All integration tests PASSED! 🚀\n");
        return 0;
    } else {
        printf("Some integration tests FAILED! 🔧\n");
        return 1;
    }
}