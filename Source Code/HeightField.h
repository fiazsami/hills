//	Copyright (c) 2006 Chris Kent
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

#import <Cocoa/Cocoa.h>

@class Texture;

struct vertex
{
	float x;
	float y;
	float z;
	float u0;
	float v0;
	float u1;
	float v1;
};

@interface HeightField : NSObject
{
	struct vertex *mVertices;
	int mNumberOfVertices;
	
	uint32_t *mIndices;
	int mNumberOfIndices;
	
	NSImage *mHeightImage;
	
	NSString *mDetailTextureName;
	NSString *mLightTextureName;
	
	unsigned int mGeometryGeneration;
}

+ (HeightField *)heightFieldWithFile:	(NSString *)filename
									detailTexture: (NSString *)detailTexture
									lightTexture: (NSString *)lightTexture
									gridsize:(int) gridsize;
- (id)init;
- (void)dealloc;
- (NSImage *) heightImage;

// Rebuilds the mesh from the height image at a new grid size.
- (void)makeHeightField:(int)gridsize;

// The mesh-building half of makeHeightField:, on its own so that it can be
// given a height map directly. bytes is read as one byte per pixel, pixelsWide
// to a row, and as a square.
- (void)makeHeightFieldFromBytes:(const unsigned char *)bytes pixelsWide:(int)pixelsWide gridsize:(int)gridsize;

// The mesh: a square grid of vertices in x and z, each from -0.5 up to but not
// reaching 0.5, heights in [0, 1), and the indices of two triangles per cell.
- (const struct vertex *)vertices;
- (int)vertexCount;
- (const uint32_t *)indices;
- (int)indexCount;

// Goes up every time the mesh is rebuilt, so that whatever is drawing it can
// tell its own copy has gone stale.
- (unsigned int)geometryGeneration;

// File names of the two textures the mesh is drawn with: u0/v0 address the
// detail texture and u1/v1 the light map. Either may be nil.
- (NSString *)detailTextureName;
- (NSString *)lightTextureName;

@end
