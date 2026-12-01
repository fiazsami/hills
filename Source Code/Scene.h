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
#import <simd/simd.h>

@class HeightField;
@class Camera;
@class SkyDome;

// Everything about one frame that is not geometry: where things go and how
// they are shaded. The matrices follow the conventions in HillsMatrix.h.
typedef struct
{
	matrix_float4x4 view;
	matrix_float4x4 terrainModel;
	matrix_float4x4 skyModel;

	// The terrain drawn as lines, and no sky.
	BOOL wireframe;

	// Exponential-squared fog, as GL_EXP2: a fragment keeps
	// exp(-(fogDensity * distance)^2) of its own colour.
	BOOL fog;
	float fogDensity;
	float fogColour[4];
} HillsFrame;

@interface Scene : NSObject
{
	HeightField *mHeightField;
	SkyDome *mSkyDome;
	Camera *mCamera;
	
    BOOL mWireFrame;
	BOOL mAnimate;
	float mSpeed;
	float mHillsHeight;
	float mLookAhead;
	float mCameraHeight;
	int mGridSize;
	float mFogDensity;
	float mFogColour[4];
}

- (instancetype) init;
- (void) animate;

// Steps the animation if it is running, and describes the frame to draw.
- (HillsFrame) nextFrame;

// The geometry, each built the first time it is asked for. The sky is not
// drawn in wireframe, so a scene that has only ever been wireframe never
// builds one.
- (HeightField *) heightField;
- (SkyDome *) skyDome;
- (void) setWireFrame:(bool)wireframe;
- (BOOL) getWireFrame;
- (void) setAnimationSpeed: (float)speed;
- (void) setHillsHeight: (float)height;
- (void) setLookAhead: (float)distance;
- (float)getLookAhead;
- (void) setCameraHeight: (float)height;
- (float) getCameraHeight;
- (void) setGridSize: (int)gridsize;
- (float) getAnimationSpeed;
- (void) setAnimate:(BOOL)animate;
- (BOOL) getAnimate;
- (void) setFogDensity: (float) fog_density;
- (void) setFogColour_red: (float)red green:(float)green blue:(float)blue alpha:(float)alpha;
- (Camera *) camera;

@end
