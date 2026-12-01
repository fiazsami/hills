/* Tests for HillsMatrix: the projection, view and model matrices that used to
 * be built by gluPerspective, gluLookAt and the GL matrix stack.
 *
 * Expected values are worked out from the definitions -- a matrix is checked
 * by what it does to a point whose image is known -- not read off a run. The
 * pixel-level agreement with what OpenGL computed for itself is a separate
 * check, tools/seamcheck.sh, and needs a GPU.
 */

#include "harness.h"

#include "HillsMatrix.h"

#include <math.h>

static const float kTol = 1e-5f;

static simd_float4 transform(matrix_float4x4 m, float x, float y, float z)
{
    return simd_mul(m, simd_make_float4(x, y, z, 1.0f));
}

static void check_point(simd_float4 actual, float x, float y, float z, float w)
{
    CHECK_NEAR(actual.x, x, kTol);
    CHECK_NEAR(actual.y, y, kTol);
    CHECK_NEAR(actual.z, z, kTol);
    CHECK_NEAR(actual.w, w, kTol);
}

TEST(perspective_has_the_entries_gluPerspective_documents)
{
    /* A 90 degree field of view makes the cotangent 1, so every entry is a
     * small exact number: f/aspect, f, -(far+near)/(far-near), and
     * -2*far*near/(far-near), with -1 carrying -z into w. */
    matrix_float4x4 m = HillsPerspective(90.0, 2.0, 1.0, 3.0);

    CHECK_NEAR(m.columns[0].x, 0.5f, kTol);
    CHECK_NEAR(m.columns[1].y, 1.0f, kTol);
    CHECK_NEAR(m.columns[2].z, -2.0f, kTol);
    CHECK_NEAR(m.columns[2].w, -1.0f, kTol);
    CHECK_NEAR(m.columns[3].z, -3.0f, kTol);

    /* And nothing anywhere else. */
    float sum = 0.0f;
    for (int c = 0; c < 4; c++)
        for (int r = 0; r < 4; r++)
            sum += fabsf(m.columns[c][r]);
    CHECK_NEAR(sum, 0.5f + 1.0f + 2.0f + 1.0f + 3.0f, kTol);
}

TEST(perspective_maps_the_near_and_far_planes_to_the_ends_of_clip_depth)
{
    /* OpenGL's depth range: -1 at the near plane, +1 at the far one, after
     * the divide by w. The saver's own planes, 0.1 and 1000. */
    matrix_float4x4 m = HillsPerspective(30.0, 1.6, 0.1, 1000.0);

    simd_float4 near = transform(m, 0.0f, 0.0f, -0.1f);
    simd_float4 far = transform(m, 0.0f, 0.0f, -1000.0f);

    CHECK_NEAR(near.z / near.w, -1.0f, 1e-4f);
    CHECK_NEAR(far.z / far.w, 1.0f, 1e-4f);
}

TEST(perspective_puts_the_edge_of_the_field_of_view_at_the_edge_of_clip_space)
{
    /* A point half the field of view above the axis lands on y = 1, and one
     * as far to the side as the aspect ratio allows lands on x = 1. */
    const double fovy = 30.0, aspect = 1.6;
    matrix_float4x4 m = HillsPerspective(fovy, aspect, 0.1, 1000.0);

    float top = (float)tan(fovy / 2.0 * M_PI / 180.0) * 10.0f;
    simd_float4 corner = transform(m, top * (float)aspect, top, -10.0f);

    CHECK_NEAR(corner.x / corner.w, 1.0f, 1e-4f);
    CHECK_NEAR(corner.y / corner.w, 1.0f, 1e-4f);
}

TEST(perspective_with_no_answer_is_the_identity)
{
    /* CHARACTERIZATION. gluPerspective returns without multiplying when the
     * aspect ratio is zero, the planes coincide, or the field of view is
     * zero, leaving the identity projection that was there. A view resized
     * to zero width asks for exactly the first of those, and the alternative
     * is a matrix of infinities handed to the renderer. */
    const matrix_float4x4 cases[] = {
        HillsPerspective(30.0, 0.0, 0.1, 1000.0),
        HillsPerspective(30.0, 1.6, 5.0, 5.0),
        HillsPerspective(0.0, 1.6, 0.1, 1000.0),
    };

    for (int i = 0; i < 3; i++)
        for (int c = 0; c < 4; c++)
            for (int r = 0; r < 4; r++)
                CHECK_NEAR(cases[i].columns[c][r], c == r ? 1.0f : 0.0f, 0.0f);
}

TEST(look_at_down_minus_z_from_the_origin_is_the_identity)
{
    /* Eye space looks down -z with +y up, so asking for exactly that view
     * from the origin must change nothing. */
    matrix_float4x4 m = HillsLookAt(simd_make_float3(0, 0, 0), simd_make_float3(0, 0, -1),
                                    simd_make_float3(0, 1, 0));

    check_point(transform(m, 1.0f, 2.0f, 3.0f), 1.0f, 2.0f, 3.0f, 1.0f);
}

TEST(look_at_puts_the_eye_at_the_origin_and_the_centre_straight_ahead)
{
    /* Whatever the direction, the eye maps to the origin and the centre to a
     * point on -z as far away as the two were apart: 3-4-5 here. */
    simd_float3 eye = simd_make_float3(3.0f, 1.0f, 4.0f);
    simd_float3 centre = simd_make_float3(0.0f, 1.0f, 0.0f);
    matrix_float4x4 m = HillsLookAt(eye, centre, simd_make_float3(0, 1, 0));

    check_point(transform(m, eye.x, eye.y, eye.z), 0.0f, 0.0f, 0.0f, 1.0f);
    check_point(transform(m, centre.x, centre.y, centre.z), 0.0f, 0.0f, -5.0f, 1.0f);
}

TEST(look_at_keeps_up_up_and_puts_the_right_hand_side_on_plus_x)
{
    /* Looking along -x from (5, 0, 0): world +y is still up, and the world
     * direction on the viewer's right is -z, which must come out as +x. Get
     * the cross product the wrong way round and the picture is mirrored. */
    matrix_float4x4 m = HillsLookAt(simd_make_float3(5, 0, 0), simd_make_float3(0, 0, 0),
                                    simd_make_float3(0, 1, 0));

    check_point(transform(m, 5.0f, 1.0f, 0.0f), 0.0f, 1.0f, 0.0f, 1.0f);
    check_point(transform(m, 5.0f, 0.0f, -1.0f), 1.0f, 0.0f, 0.0f, 1.0f);
}

TEST(look_at_levels_a_tilted_up_vector)
{
    /* Up is only a hint: looking down at 45 degrees with up given as +y, the
     * eye-space up axis is perpendicular to the view direction, not +y. A
     * point one unit along that axis from the eye must read as (0, 1, 0). */
    const float h = 0.70710678f;
    matrix_float4x4 m = HillsLookAt(simd_make_float3(0, 1, 1), simd_make_float3(0, 0, 0),
                                    simd_make_float3(0, 1, 0));

    check_point(transform(m, 0.0f, 1.0f + h, 1.0f - h), 0.0f, 1.0f, 0.0f, 1.0f);
}

TEST(look_at_survives_an_eye_on_top_of_its_centre)
{
    /* CHARACTERIZATION. There is no view direction to normalize, and
     * gluLookAt's answer is to leave the zero vector alone instead of
     * dividing by its length. The result is useless as a view but it is
     * finite, which matters because the camera can be driven there: the
     * scroll wheel shrinks its distance towards zero. */
    matrix_float4x4 m = HillsLookAt(simd_make_float3(2, 3, 4), simd_make_float3(2, 3, 4),
                                    simd_make_float3(0, 1, 0));

    for (int c = 0; c < 4; c++)
        for (int r = 0; r < 4; r++)
            CHECK(isfinite(m.columns[c][r]));

    check_point(transform(m, 7.0f, 8.0f, 9.0f), 0.0f, 0.0f, 0.0f, 1.0f);
}

TEST(terrain_model_stretches_the_unit_grid_and_centres_its_height)
{
    /* The grid spans -0.5..0.5 in x and z and 0..1 in height. Hills 4 units
     * tall occupy y from -2 to 2 over a 100 unit square. */
    matrix_float4x4 m = HillsTerrainModel(4.0f);

    check_point(transform(m, 0.5f, 1.0f, -0.5f), 50.0f, 2.0f, -50.0f, 1.0f);
    check_point(transform(m, 0.0f, 0.0f, 0.0f), 0.0f, -2.0f, 0.0f, 1.0f);
    check_point(transform(m, -0.5f, 0.5f, 0.5f), -50.0f, 0.0f, 50.0f, 1.0f);
}

TEST(sky_model_stands_the_dome_up_and_sinks_it)
{
    /* The dome is generated with z as its axis. Three quarters of a turn
     * about x sends (x, y, z) to (x, z, -y), and the whole thing drops 5. */
    matrix_float4x4 m = HillsSkyModel();

    check_point(transform(m, 0.0f, 0.0f, 75.0f), 0.0f, 70.0f, 0.0f, 1.0f);
    check_point(transform(m, 1.0f, 2.0f, 3.0f), 1.0f, -2.0f, -2.0f, 1.0f);
}
