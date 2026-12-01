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

#import "HeightField.h"

@interface HeightField (PrivateMethods)
- (void)loadImage:(NSString *)path;
@end

@implementation HeightField

+ (HeightField *)heightFieldWithFile:	(NSString *)filename
									detailTexture: (NSString *)detailTexture
									lightTexture: (NSString *)lightTexture
									gridsize:(int) gridsize
{
	HeightField *heightField = [[HeightField alloc] init];
	
	if(heightField != nil)
	{
		[heightField loadImage:filename];
	
		[heightField makeHeightField:gridsize];
		
		heightField->mDetailTextureName = [detailTexture copy];
		heightField->mLightTextureName = [lightTexture copy];
	}
	
    return heightField;
}

- (NSImage *) heightImage
{
	return mHeightImage;
}

- (id)init
{
	return [super init];
}

- (void) loadImage:(NSString *)path
{
	if (path && [path length] > 0)
	{
#ifdef SCREENSAVER
		NSString *ss_path = [[NSBundle bundleForClass:[self class]] pathForImageResource:path];
		
		mHeightImage = [[NSImage alloc] initWithContentsOfFile:ss_path];
#else
		// First we'll look in the main bundle for an image with this name
		mHeightImage = [NSImage imageNamed:path];
		
		if (mHeightImage == nil)
		{
			// Now we'll look for one by it's path
			mHeightImage = [[NSImage alloc] initWithContentsOfFile:path];
		}
#endif
	}
}

- (void)makeHeightField:(int)gridsize
{
    NSBitmapImageRep *bitmap;

    bitmap = [[NSBitmapImageRep alloc]initWithData: [mHeightImage TIFFRepresentation]];

    if (bitmap == nil)
	{
		NSLog(@"makeHeightField : failed to create bitmap");
	}
	else
	{
		[self makeHeightFieldFromBytes:[bitmap bitmapData] pixelsWide:(int)[bitmap pixelsWide] gridsize:gridsize];
	}
}

- (void)makeHeightFieldFromBytes:(const unsigned char *)srcBuffer pixelsWide:(int)pixelsWide gridsize:(int)gridsize
{
	{
		// size is the number of vertex in a row in the resulting mesh
		// for example, we can have a 1024x1024 map but we want a 64x64 mesh
		// so we need to subsample the map
		int thegridsize = gridsize;
		
		float step = (float)pixelsWide / (float)gridsize;
		
		if (step < 1)
		{
			thegridsize = pixelsWide;
			step = 1;
		}

		float lighttex_delta = 1.0f / pixelsWide;
		float detailtex_delta = 32.0f / pixelsWide;
		
		struct vertex v;
		int i = 0;

		// Loop through pixels in the map
		mNumberOfVertices = thegridsize * thegridsize;

		if(mVertices)
			free(mVertices);

		mVertices = (struct vertex *)malloc(sizeof(struct vertex) * mNumberOfVertices);

		int x, y;
		for (y=0; y < thegridsize; y++) {
			for (x=0; x < thegridsize; x++) {
				i = y*thegridsize + x;
				v.x = ( (float) x / (float) thegridsize - 0.5f);
				v.z = ( (float) y / (float) thegridsize - 0.5f);
				int x_pixel = (int) (((float)x * step) + 0.5);
				int y_pixel = (int) (((float)y * step) + 0.5);
				int index = (y_pixel * pixelsWide) + x_pixel;
				v.y = (float)(srcBuffer[index])/256.0f;
				v.u0 = (float)x*step        * detailtex_delta;
				v.v0 = 1.0f - (float)y*step * detailtex_delta;
				v.u1 = (float)x*step        * lighttex_delta;
				v.v1 = 1.0f - (float)y*step * lighttex_delta;
				mVertices[i] = v;
			}
		}

		// Make triangles indices
		mNumberOfIndices = (thegridsize-1)*(thegridsize-1)*6;
		
		if(mIndices)
			free(mIndices);
			
		mIndices = (uint32_t *)malloc(sizeof(uint32_t) * mNumberOfIndices);
		int j = 0;
		for (y=0; y < thegridsize-1; y++)
		{
			for (x=0; x < thegridsize-1; x++)
			{
				i = y*(thegridsize)+x;
				mIndices[j++] = i;
				mIndices[j++] = i+1;
				mIndices[j++] = i+thegridsize;
				mIndices[j++] = i+thegridsize+1;
				mIndices[j++] = i+thegridsize;
				mIndices[j++] = i+1;
			}
		}

		mGeometryGeneration++;
	}
}

- (const struct vertex *)vertices
{
	return mVertices;
}

- (int)vertexCount
{
	return mNumberOfVertices;
}

- (const uint32_t *)indices
{
	return mIndices;
}

- (int)indexCount
{
	return mNumberOfIndices;
}

- (unsigned int)geometryGeneration
{
	return mGeometryGeneration;
}

- (NSString *)detailTextureName
{
	return mDetailTextureName;
}

- (NSString *)lightTextureName
{
	return mLightTextureName;
}

- (void)dealloc
{
	if(mVertices)
		free(mVertices);
	
	if(mIndices)
		free(mIndices);
}

@end
