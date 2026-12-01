/* Tests for HeightField: the terrain mesh built from a height map.
 *
 * The map used throughout is 4 pixels square with pixel (x, y) holding
 * 16 * (4y + x), so every pixel is distinct, a height says which pixel it was
 * read from, and each one divides by 256 exactly.
 *
 * Manual retain-release like the other drivers here, and for the same reason
 * nothing is released.
 */

#import "harness.h"

#import "HeightField.h"

static const float kTol = 1e-6f;

enum { kMapWide = 4 };

static const unsigned char *heightMap(void)
{
    static unsigned char map[kMapWide * kMapWide];
    for (int i = 0; i < kMapWide * kMapWide; i++)
        map[i] = (unsigned char)(16 * i);
    return map;
}

static HeightField *fieldWithGrid(int gridsize)
{
    HeightField *field = [[HeightField alloc] init];
    [field makeHeightFieldFromBytes:heightMap() pixelsWide:kMapWide gridsize:gridsize];
    return field;
}

TEST(height_field_is_empty_until_built)
{
    HeightField *field = [[HeightField alloc] init];
    CHECK([field vertexCount] == 0);
    CHECK([field indexCount] == 0);
    CHECK([field vertices] == NULL);
    CHECK([field indices] == NULL);
    CHECK([field geometryGeneration] == 0);
}

TEST(grid_of_n_has_n_squared_vertices_and_two_triangles_per_cell)
{
    HeightField *field = fieldWithGrid(3);
    CHECK([field vertexCount] == 9);
    CHECK([field indexCount] == 2 * 2 * 6);
}

TEST(vertices_span_the_unit_square_from_minus_a_half_without_reaching_a_half)
{
    /* CHARACTERIZATION. Position is index / gridsize - 0.5, not
     * index / (gridsize - 1) - 0.5, so the last row and column stop one cell
     * short of +0.5 and the mesh is not centred on the origin. */
    const struct vertex *v = [fieldWithGrid(2) vertices];

    CHECK_NEAR(v[0].x, -0.5f, kTol);
    CHECK_NEAR(v[0].z, -0.5f, kTol);
    CHECK_NEAR(v[1].x, 0.0f, kTol);
    CHECK_NEAR(v[1].z, -0.5f, kTol);
    CHECK_NEAR(v[2].x, -0.5f, kTol);
    CHECK_NEAR(v[2].z, 0.0f, kTol);
    CHECK_NEAR(v[3].x, 0.0f, kTol);
    CHECK_NEAR(v[3].z, 0.0f, kTol);
}

TEST(heights_are_the_sampled_pixels_over_256)
{
    /* A 2 by 2 grid over a 4 pixel map steps 2 pixels at a time, so it reads
     * pixels (0,0), (2,0), (0,2) and (2,2): values 0, 32, 128 and 160. The
     * divisor is 256, so a white pixel is just short of full height. */
    const struct vertex *v = [fieldWithGrid(2) vertices];

    CHECK_NEAR(v[0].y, 0.0f, kTol);
    CHECK_NEAR(v[1].y, 32.0f / 256.0f, kTol);
    CHECK_NEAR(v[2].y, 128.0f / 256.0f, kTol);
    CHECK_NEAR(v[3].y, 160.0f / 256.0f, kTol);
}

TEST(sampling_rounds_to_the_nearest_pixel)
{
    /* A 3 by 3 grid steps 4/3 of a pixel: columns land on 0, 1.33 and 2.67,
     * which round to pixels 0, 1 and 3 -- not 0, 1 and 2, which is what
     * truncating would give. */
    const struct vertex *v = [fieldWithGrid(3) vertices];

    CHECK_NEAR(v[0].y, 0.0f, kTol);
    CHECK_NEAR(v[1].y, 16.0f / 256.0f, kTol);
    CHECK_NEAR(v[2].y, 48.0f / 256.0f, kTol);

    /* Rows round the same way: the last row reads pixel row 3. */
    CHECK_NEAR(v[6].y, (16.0f * 12.0f) / 256.0f, kTol);
    CHECK_NEAR(v[8].y, (16.0f * 15.0f) / 256.0f, kTol);
}

TEST(light_map_coordinates_cover_the_map_once_and_flip_v)
{
    /* u1 is the pixel column as a fraction of the map's width; v1 is the
     * same for rows, measured down from 1. */
    const struct vertex *v = [fieldWithGrid(2) vertices];

    CHECK_NEAR(v[0].u1, 0.0f, kTol);
    CHECK_NEAR(v[0].v1, 1.0f, kTol);
    CHECK_NEAR(v[1].u1, 0.5f, kTol);
    CHECK_NEAR(v[1].v1, 1.0f, kTol);
    CHECK_NEAR(v[2].u1, 0.0f, kTol);
    CHECK_NEAR(v[2].v1, 0.5f, kTol);
    CHECK_NEAR(v[3].u1, 0.5f, kTol);
    CHECK_NEAR(v[3].v1, 0.5f, kTol);
}

TEST(detail_coordinates_repeat_32_times_across_the_map)
{
    /* The same layout at 32 times the rate, so the detail texture tiles: half
     * way across the map is 16 repeats, and v0 runs from 1 down to -15. */
    const struct vertex *v = [fieldWithGrid(2) vertices];

    CHECK_NEAR(v[0].u0, 0.0f, kTol);
    CHECK_NEAR(v[0].v0, 1.0f, kTol);
    CHECK_NEAR(v[1].u0, 16.0f, kTol);
    CHECK_NEAR(v[1].v0, 1.0f, kTol);
    CHECK_NEAR(v[2].u0, 0.0f, kTol);
    CHECK_NEAR(v[2].v0, -15.0f, kTol);
    CHECK_NEAR(v[3].u0, 16.0f, kTol);
    CHECK_NEAR(v[3].v0, -15.0f, kTol);
}

TEST(each_cell_is_two_triangles_sharing_its_diagonal)
{
    /* One cell, corners numbered row by row: 0 1 / 2 3. The triangles are
     * (0, 1, 2) and (3, 2, 1), which wind opposite ways round in index order
     * but the same way in space, and share the 1-2 diagonal. */
    const uint32_t *one = [fieldWithGrid(2) indices];
    CHECK(one[0] == 0 && one[1] == 1 && one[2] == 2);
    CHECK(one[3] == 3 && one[4] == 2 && one[5] == 1);

    /* In a larger grid the second row of cells starts a row of vertices in:
     * the last cell of a 3 by 3 grid has corners 4 5 / 7 8. */
    HeightField *field = fieldWithGrid(3);
    const uint32_t *last = [field indices] + [field indexCount] - 6;
    CHECK(last[0] == 4 && last[1] == 5 && last[2] == 7);
    CHECK(last[3] == 8 && last[4] == 7 && last[5] == 5);
}

TEST(a_grid_finer_than_the_map_is_capped_at_one_vertex_per_pixel)
{
    /* Asking for 8 across a 4 pixel map gives 4: there is nothing to sample
     * between pixels. Every pixel is then read exactly once, in order. */
    HeightField *field = fieldWithGrid(8);
    CHECK([field vertexCount] == 16);
    CHECK([field indexCount] == 3 * 3 * 6);

    const struct vertex *v = [field vertices];
    for (int i = 0; i < 16; i++)
        CHECK_NEAR(v[i].y, (16.0f * i) / 256.0f, kTol);

    CHECK_NEAR(v[5].x, -0.25f, kTol);
    CHECK_NEAR(v[5].z, -0.25f, kTol);
}

TEST(rebuilding_replaces_the_mesh_and_advances_the_generation)
{
    /* The generation is how a renderer holding a copy of the mesh learns
     * that it is stale, so it has to move on every rebuild -- including one
     * that happens to produce a mesh of the same size. */
    HeightField *field = fieldWithGrid(2);
    CHECK([field geometryGeneration] == 1);

    [field makeHeightFieldFromBytes:heightMap() pixelsWide:kMapWide gridsize:3];
    CHECK([field geometryGeneration] == 2);
    CHECK([field vertexCount] == 9);

    [field makeHeightFieldFromBytes:heightMap() pixelsWide:kMapWide gridsize:3];
    CHECK([field geometryGeneration] == 3);
    CHECK([field vertexCount] == 9);
}

/* Writes the 4 by 4 map as an 8-bit greyscale PNG and returns its path. */
static NSString *writeHeightMapImage(void)
{
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc]
        initWithBitmapDataPlanes:NULL pixelsWide:kMapWide pixelsHigh:kMapWide
        bitsPerSample:8 samplesPerPixel:1 hasAlpha:NO isPlanar:NO
        colorSpaceName:NSDeviceWhiteColorSpace bytesPerRow:kMapWide bitsPerPixel:8];
    memcpy([rep bitmapData], heightMap(), kMapWide * kMapWide);

    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:
        [NSString stringWithFormat:@"hills-test-heightmap-%d.png", (int)getpid()]];
    NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    return [png writeToFile:path atomically:YES] ? path : nil;
}

TEST(a_height_field_from_a_file_reads_the_image_and_remembers_its_textures)
{
    /* The whole route the saver takes: an image file, through NSImage and a
     * TIFF round trip to bytes, into the same mesh the bytes give directly.
     * That round trip is where a greyscale map could come back with more
     * than one byte per pixel, which makeHeightField: does not allow for. */
    NSString *path = writeHeightMapImage();
    CHECK(path != nil);
    if (path == nil)
        return;

    HeightField *field = [HeightField heightFieldWithFile:path detailTexture:@"grass.jpg"
                                             lightTexture:@"lightmap.png" gridsize:2];
    [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];

    CHECK([field heightImage] != nil);
    CHECK([[field detailTextureName] isEqualToString:@"grass.jpg"]);
    CHECK([[field lightTextureName] isEqualToString:@"lightmap.png"]);
    CHECK([field geometryGeneration] == 1);

    CHECK([field vertexCount] == 4);
    if ([field vertexCount] != 4)
        return;

    const struct vertex *v = [field vertices];
    CHECK_NEAR(v[0].y, 0.0f, kTol);
    CHECK_NEAR(v[1].y, 32.0f / 256.0f, kTol);
    CHECK_NEAR(v[2].y, 128.0f / 256.0f, kTol);
    CHECK_NEAR(v[3].y, 160.0f / 256.0f, kTol);
}

TEST(a_height_field_with_no_image_builds_nothing)
{
    /* A file that is not there leaves the field empty rather than crashing:
     * no bitmap, so no mesh and no change of generation. The textures are
     * still remembered, and may be nil. */
    HeightField *field = [HeightField heightFieldWithFile:@"/nonexistent/hills-no-such-map.png"
                                            detailTexture:nil lightTexture:nil gridsize:2];

    CHECK(field != nil);
    CHECK([field heightImage] == nil);
    CHECK([field vertexCount] == 0);
    CHECK([field geometryGeneration] == 0);
    CHECK([field detailTextureName] == nil);
    CHECK([field lightTextureName] == nil);
}
