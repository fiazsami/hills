//	Copyright (c) 2026
//
//	Hills is free software; you can redistribute it and/or modify
//	it under the terms of the GNU General Public License as published by
//	the Free Software Foundation; either version 2 of the License, or
//	(at your option) any later version.
//
//	Hills is distributed in the hope that it will be useful,
//	but WITHOUT ANY WARRANTY; without even the implied warranty of
//	MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//	GNU General Public License for more details.
//
//	You should have received a copy of the GNU General Public License
//	along with Hills; if not, write to the Free Software
//	Foundation, Inc., 51 Franklin St, Fifth Floor, Boston, MA  02110-1301  USA

// Renders a fixed set of Hills frames offscreen, and compares two such sets.
// tools/seamcheck.sh drives it; read that first.
//
//	seamshot <out-dir>            render every shot into <out-dir>
//	seamshot --compare <a> <b> [largest-difference [percent-differing]]
//	                              compare two rendered sets, shot by shot
//
// Two sets are the same picture when, in every shot, no channel of any pixel
// differs by more than largest-difference (out of 255) AND no more than
// percent-differing of the pixels differ at all. Both default to 0. It takes
// both limits to mean anything: a few pixels far apart is an edge that moved
// by a pixel, but a gradient that slid sideways changes most of the frame by
// very little, and a limit on size alone passes it.
//
// It is built against whichever tree it is pointed at, including ones that
// predate the renderer split, so it reaches the scene through whichever of the
// two interfaces that tree has (see drawScene below).
//
// The shots are stills: the animation is switched off and the camera placed by
// hand, because -[Scene animate] reads the wall clock and no two runs of it
// agree. What the camera path does is therefore NOT covered here.
//
// The shots run in order in one context on purpose. Hills caches its geometry
// in display lists and rebuilds them when the wireframe flag or the grid size
// changes, so "solid after wireframe" and "after a grid change" are states
// only a sequence can reach.

#import <Cocoa/Cocoa.h>
#import <OpenGL/gl.h>
#import <OpenGL/glext.h>

#import "Scene.h"
#import "Camera.h"

#if __has_include("HillsGLRenderer.h")
#import "HillsGLRenderer.h"
#define HAS_RENDERER 1
#else
#define HAS_RENDERER 0
#endif

enum { kWidth = 640, kHeight = 400 };

typedef struct
{
	const char *name;
	float eye[3];
	float centre[3];
	BOOL wireframe;
	float fogDensity;	// as -setFogDensity: takes it, already scaled by 0.01
	float hillsHeight;
	int gridSize;
} Shot;

static const Shot kShots[] =
{
	// On the animation's own circle, at the default camera height.
	{ "path",        { 25, 2, 0 },    { 24, 0, 5 }, NO,  0.0f,  3.75f, 151 },
	// The same frame again. The first one compiles the display lists as it
	// draws; every later one replays them, which is what the saver shows for
	// all but its first frame.
	{ "path-again",  { 25, 2, 0 },    { 24, 0, 5 }, NO,  0.0f,  3.75f, 151 },
	{ "overview",    { 0, 20, 60 },   { 0, 0, 0 },  NO,  0.0f,  3.75f, 151 },
	{ "fog",         { 25, 2, 0 },    { 24, 0, 5 }, NO,  0.02f, 3.75f, 151 },
	{ "wireframe",   { 0, 20, 60 },   { 0, 0, 0 },  YES, 0.0f,  3.75f, 151 },
	{ "solid-again", { -30, 5, -30 }, { 0, 0, 0 },  NO,  0.0f,  3.75f, 151 },
	{ "coarse-grid", { 0, 20, 60 },   { 0, 0, 0 },  NO,  0.0f,  3.75f, 40 },
	{ "tall-hills",  { 25, 6, 0 },    { 24, 0, 5 }, NO,  0.0f,  12.0f, 40 },
	// Looking up, where the sky's colour runs past the end of its gradient.
	{ "zenith",      { 0, 2, 0 },     { 10, 40, 0 }, NO, 0.0f,  3.75f, 40 },
};
enum { kShotCount = sizeof(kShots) / sizeof(kShots[0]) };

static NSString *rawPath(NSString *dir, const char *name)
{
	return [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%s.rgba", name]];
}

static BOOL writePNG(const unsigned char *pixels, NSString *path)
{
	NSBitmapImageRep *rep = [[NSBitmapImageRep alloc]
		initWithBitmapDataPlanes:NULL pixelsWide:kWidth pixelsHigh:kHeight
		bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO
		colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:kWidth * 4 bitsPerPixel:32];

	// glReadPixels returns the bottom row first; a PNG wants the top one.
	// Alpha is forced opaque: the scene clears to alpha 0 and a viewer would
	// otherwise show nothing.
	unsigned char *dst = [rep bitmapData];
	for (int y = 0; y < kHeight; y++)
	{
		const unsigned char *src = pixels + (size_t)(kHeight - 1 - y) * kWidth * 4;
		for (int x = 0; x < kWidth; x++)
		{
			dst[0] = src[0]; dst[1] = src[1]; dst[2] = src[2]; dst[3] = 255;
			dst += 4; src += 4;
		}
	}
	return [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
		writeToFile:path atomically:YES];
}

#if HAS_RENDERER
static HillsGLRenderer *sRenderer;
#endif

static void drawScene(Scene *scene)
{
	NSRect viewport = NSMakeRect(0, 0, kWidth, kHeight);
#if HAS_RENDERER
	if (sRenderer == nil)
		sRenderer = [[HillsGLRenderer alloc] init];
	[sRenderer setViewportRect:viewport];
	[sRenderer renderScene:scene];
#else
	[scene setViewportRect:viewport];
	[scene render];
#endif
}

static int render(NSString *outDir)
{
	// The attributes HillsOpenGLView asks for, less the double buffer and the
	// multisampling: the frame goes to a framebuffer object, and multisample
	// resolve is one more thing that could differ between two runs.
	NSOpenGLPixelFormatAttribute attrs[] =
	{
		NSOpenGLPFANoRecovery,
		NSOpenGLPFAColorSize, 32,
		NSOpenGLPFADepthSize, 24,
		NSOpenGLPFAAccelerated,
		NSOpenGLPFAAllowOfflineRenderers,
		0
	};
	NSOpenGLPixelFormat *format = [[NSOpenGLPixelFormat alloc] initWithAttributes:attrs];
	NSOpenGLContext *context = [[NSOpenGLContext alloc] initWithFormat:format shareContext:nil];
	if (context == nil)
	{
		fprintf(stderr, "seamshot: no OpenGL context\n");
		return 2;
	}
	[context makeCurrentContext];

	GLuint framebuffer, colour, depth;
	glGenFramebuffersEXT(1, &framebuffer);
	glBindFramebufferEXT(GL_FRAMEBUFFER_EXT, framebuffer);
	glGenRenderbuffersEXT(1, &colour);
	glBindRenderbufferEXT(GL_RENDERBUFFER_EXT, colour);
	glRenderbufferStorageEXT(GL_RENDERBUFFER_EXT, GL_RGBA8, kWidth, kHeight);
	glFramebufferRenderbufferEXT(GL_FRAMEBUFFER_EXT, GL_COLOR_ATTACHMENT0_EXT, GL_RENDERBUFFER_EXT, colour);
	glGenRenderbuffersEXT(1, &depth);
	glBindRenderbufferEXT(GL_RENDERBUFFER_EXT, depth);
	glRenderbufferStorageEXT(GL_RENDERBUFFER_EXT, GL_DEPTH_COMPONENT24, kWidth, kHeight);
	glFramebufferRenderbufferEXT(GL_FRAMEBUFFER_EXT, GL_DEPTH_ATTACHMENT_EXT, GL_RENDERBUFFER_EXT, depth);
	if (glCheckFramebufferStatusEXT(GL_FRAMEBUFFER_EXT) != GL_FRAMEBUFFER_COMPLETE_EXT)
	{
		fprintf(stderr, "seamshot: framebuffer incomplete\n");
		return 2;
	}

	Scene *scene = [[Scene alloc] init];
	[scene setAnimate:NO];
	[scene setFogColour_red:0.8f green:0.85f blue:0.9f alpha:1.0f];

	unsigned char *pixels = malloc((size_t)kWidth * kHeight * 4);
	for (int i = 0; i < kShotCount; i++)
	{
		const Shot *shot = &kShots[i];
		[scene setWireFrame:shot->wireframe];
		[scene setFogDensity:shot->fogDensity];
		[scene setHillsHeight:shot->hillsHeight];
		[scene setGridSize:shot->gridSize];
		[[scene camera] lookAt_x:shot->centre[0] y:shot->centre[1] z:shot->centre[2]];
		[[scene camera] positionAt_x:shot->eye[0] y:shot->eye[1] z:shot->eye[2]];

		drawScene(scene);

		glPixelStorei(GL_PACK_ALIGNMENT, 1);
		glReadPixels(0, 0, kWidth, kHeight, GL_RGBA, GL_UNSIGNED_BYTE, pixels);
		GLenum error = glGetError();
		if (error != GL_NO_ERROR)
		{
			fprintf(stderr, "seamshot: %s: GL error 0x%04x\n", shot->name, error);
			return 2;
		}

		NSData *data = [NSData dataWithBytesNoCopy:pixels length:(size_t)kWidth * kHeight * 4 freeWhenDone:NO];
		NSString *png = [outDir stringByAppendingPathComponent:[NSString stringWithFormat:@"%s.png", shot->name]];
		if (![data writeToFile:rawPath(outDir, shot->name) atomically:YES] || !writePNG(pixels, png))
		{
			fprintf(stderr, "seamshot: cannot write %s into %s\n", shot->name, outDir.fileSystemRepresentation);
			return 2;
		}
	}
	free(pixels);
	return 0;
}

// A frame that is one flat colour proves nothing by matching another one: a
// scene that failed to load its heightmap, or drew nothing at all, compares
// equal to itself on both sides. So each shot must show some range of colour
// before its comparison counts.
static int distinctColours(const unsigned char *pixels, size_t count, int limit)
{
	NSMutableSet *seen = [NSMutableSet set];
	for (size_t i = 0; i < count && (int)seen.count < limit; i++)
	{
		const unsigned char *p = pixels + i * 4;
		[seen addObject:@((p[0] << 16) | (p[1] << 8) | p[2])];
	}
	return (int)seen.count;
}

static int compare(NSString *a, NSString *b, int largestAllowed, double percentAllowed)
{
	enum { kMinimumColours = 16 };
	const size_t pixelCount = (size_t)kWidth * kHeight;
	BOOL same = YES;

	for (int i = 0; i < kShotCount; i++)
	{
		const char *name = kShots[i].name;
		NSData *left = [NSData dataWithContentsOfFile:rawPath(a, name)];
		NSData *right = [NSData dataWithContentsOfFile:rawPath(b, name)];
		if (left.length != pixelCount * 4 || right.length != pixelCount * 4)
		{
			fprintf(stderr, "seamshot: %s: missing or wrong-sized image\n", name);
			return 2;
		}

		const unsigned char *l = left.bytes, *r = right.bytes;
		int colours = distinctColours(l, pixelCount, kMinimumColours);
		if (colours < kMinimumColours)
		{
			printf("%-12s BLANK: only %d distinct colours, nothing to compare\n", name, colours);
			same = NO;
			continue;
		}

		size_t differing = 0;
		int maxDelta = 0;
		for (size_t p = 0; p < pixelCount; p++)
		{
			int delta = 0;
			for (int c = 0; c < 3; c++)
			{
				int d = abs((int)l[p * 4 + c] - (int)r[p * 4 + c]);
				if (d > delta) delta = d;
			}
			if (delta > 0) differing++;
			if (delta > maxDelta) maxDelta = delta;
		}
		double percent = 100.0 * differing / pixelCount;
		BOOL within = maxDelta <= largestAllowed && percent <= percentAllowed;
		printf("%-12s %6zu of %zu pixels differ (%.3f%%), largest channel difference %d/255%s\n",
			name, differing, pixelCount, percent, maxDelta, within ? "" : "  <-- over the limit");
		if (!within) same = NO;
	}
	return same ? 0 : 1;
}

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		if (argc == 2 && argv[1][0] != '-')
			return render(@(argv[1]));
		if (argc >= 4 && argc <= 6 && strcmp(argv[1], "--compare") == 0)
			return compare(@(argv[2]), @(argv[3]), argc >= 5 ? atoi(argv[4]) : 0, argc == 6 ? atof(argv[5]) : 0.0);

		fprintf(stderr, "usage: seamshot <out-dir>\n"
		                "       seamshot --compare <dir-a> <dir-b> [largest-difference [percent-differing]]\n");
		return 2;
	}
}
