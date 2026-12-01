/* Tests for SkyDome: the hemisphere of sky, and the colour it is painted.
 *
 * generateDome walks elevation from the pole (phi = 0) to the rim (phi = 90)
 * and azimuth right round, both in 15 degree steps, and writes four vertices
 * per patch -- (phi, theta), (phi+15, theta), (phi, theta+15) and
 * (phi+15, theta+15) -- with z as the dome's axis. The whole array is drawn as
 * a single triangle strip, so the order is part of what is being pinned.
 *
 * Manual retain-release like the other drivers here, and for the same reason
 * nothing is released.
 */

#import "harness.h"

#import "SkyDome.h"

static const float kRadius = 75.0f;
static const float kTol = 1e-3f;

static SkyDome *generatedDome(void)
{
    SkyDome *dome = [[SkyDome alloc] init];
    [dome generateDome];
    return dome;
}

static void check_position(const SKYDOME_VERTEX *vertex, float x, float y, float z)
{
    CHECK_NEAR(vertex->x, x, kTol);
    CHECK_NEAR(vertex->y, y, kTol);
    CHECK_NEAR(vertex->z, z, kTol);
}

TEST(dome_is_empty_until_generated)
{
    SkyDome *dome = [[SkyDome alloc] init];
    CHECK([dome vertexCount] == 0);
    CHECK([dome vertices] == NULL);
}

TEST(dome_has_four_vertices_for_each_of_its_patches)
{
    /* 6 bands of elevation by 24 steps of azimuth, 4 vertices each. */
    CHECK([generatedDome() vertexCount] == 6 * 24 * 4);
}

TEST(regenerating_the_dome_does_not_grow_it)
{
    SkyDome *dome = generatedDome();
    [dome generateDome];
    CHECK([dome vertexCount] == 576);
    check_position(&[dome vertices][0], 0.0f, 0.0f, kRadius);
}

TEST(every_dome_vertex_is_on_the_upper_hemisphere)
{
    SkyDome *dome = generatedDome();
    const SKYDOME_VERTEX *v = [dome vertices];

    for (int i = 0; i < [dome vertexCount]; i++)
    {
        float radius = sqrtf(v[i].x * v[i].x + v[i].y * v[i].y + v[i].z * v[i].z);
        CHECK_NEAR(radius, kRadius, kTol);
        CHECK(v[i].z > -kTol);
    }
}

TEST(first_patch_runs_from_the_pole_down_one_band)
{
    /* sin 15 = 0.258819 and cos 15 = 0.965926, so one band down from the
     * pole is 19.4114 out and 72.4444 up; a 15 degree turn of that splits
     * the 19.4114 into 18.75 and 5.0240. The two pole vertices coincide. */
    const SKYDOME_VERTEX *v = [generatedDome() vertices];

    check_position(&v[0], 0.0f, 0.0f, 75.0f);
    check_position(&v[1], 19.4114f, 0.0f, 72.4444f);
    check_position(&v[2], 0.0f, 0.0f, 75.0f);
    check_position(&v[3], 18.75f, 5.0240f, 72.4444f);
}

TEST(last_patch_closes_the_rim)
{
    /* phi = 75 to 90, theta = 345 to 360: the final patch ends where the
     * first column began, on the rim at theta = 0. */
    const SKYDOME_VERTEX *v = [generatedDome() vertices];

    check_position(&v[572], 69.9759f, -18.75f, 19.4114f);
    check_position(&v[573], 72.4444f, -19.4114f, 0.0f);
    check_position(&v[574], 72.4444f, 0.0f, 19.4114f);
    check_position(&v[575], 75.0f, 0.0f, 0.0f);
}

TEST(dome_texture_coordinates_are_spherical)
{
    /* u is the bearing of the vertex in the xz-plane as a fraction of a
     * turn, and v its elevation out of that plane as a fraction of a half
     * turn, both offset to centre on 0.5. Nothing samples a texture with
     * them today -- the dome is drawn in vertex colours alone. */
    const SKYDOME_VERTEX *v = [generatedDome() vertices];

    CHECK_NEAR(v[0].u, 0.5f, kTol);
    CHECK_NEAR(v[0].v, 0.5f, kTol);

    /* 15 degrees round from +z towards +x. */
    CHECK_NEAR(v[1].u, 0.5f + 15.0f / 360.0f, kTol);
    CHECK_NEAR(v[1].v, 0.5f, kTol);

    /* y = 5.0240 of 75 is asin(0.066987) = 3.841 degrees of elevation. */
    CHECK_NEAR(v[3].v, 0.5f + 3.841f / 180.0f, kTol);
}

TEST(sky_colour_fades_from_the_rim_colour_to_the_deep_one)
{
    float rgb[3];

    SkyDomeColour(0.0f, rgb);
    CHECK_NEAR(rgb[0], 0.6f, 1e-6f);
    CHECK_NEAR(rgb[1], 0.8f, 1e-6f);
    CHECK_NEAR(rgb[2], 0.98f, 1e-6f);

    SkyDomeColour(40.0f, rgb);
    CHECK_NEAR(rgb[0], 0.067f, 1e-6f);
    CHECK_NEAR(rgb[1], 0.196f, 1e-6f);
    CHECK_NEAR(rgb[2], 0.541f, 1e-6f);

    /* Halfway is the mean of the two. */
    SkyDomeColour(20.0f, rgb);
    CHECK_NEAR(rgb[0], 0.3335f, 1e-6f);
    CHECK_NEAR(rgb[1], 0.498f, 1e-6f);
    CHECK_NEAR(rgb[2], 0.7605f, 1e-6f);
}

TEST(sky_colour_clamps_where_the_gradient_overshoots)
{
    /* CHARACTERIZATION. The gradient is defined over 40 units and the dome
     * is 75 tall, so it carries on past its end colour: at the pole it has
     * gone 1.875 of the way, which takes red and green below zero and leaves
     * blue at 0.98 - 0.439 * 1.875. OpenGL clamped those per vertex before
     * interpolating; the function does it so that every renderer agrees. */
    float rgb[3];

    SkyDomeColour(75.0f, rgb);
    CHECK_NEAR(rgb[0], 0.0f, 1e-6f);
    CHECK_NEAR(rgb[1], 0.0f, 1e-6f);
    CHECK_NEAR(rgb[2], 0.156875f, 1e-6f);

    /* And below the rim it overshoots the other way: blue passes 1. */
    SkyDomeColour(-10.0f, rgb);
    CHECK_NEAR(rgb[0], 0.73325f, 1e-6f);
    CHECK_NEAR(rgb[1], 0.951f, 1e-6f);
    CHECK_NEAR(rgb[2], 1.0f, 1e-6f);
}
