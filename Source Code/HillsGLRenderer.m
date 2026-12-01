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

#import "HillsGLRenderer.h"

#import <OpenGL/gl.h>
#import <OpenGL/glext.h>
#import <GLKit/GLKit.h>

#import "Scene.h"
#import "HeightField.h"
#import "SkyDome.h"
#import "HillsMatrix.h"

// The two display lists, by the names they have always had. They are fixed
// numbers rather than glGenLists results, so two renderers sharing a context
// (or sharing lists between contexts) would share them too.
enum
{
	kTerrainList = 1,
	kSkyList = 2
};

@implementation HillsGLRenderer
{
	// What each display list was compiled from. A list is recompiled when any
	// of it no longer matches the scene being drawn.
	BOOL mTerrainCompiled;
	__weak HeightField *mTerrainSource;
	unsigned int mTerrainGeneration;
	BOOL mTerrainWireframe;

	BOOL mSkyCompiled;
	__weak SkyDome *mSkySource;

	__weak HeightField *mTextureSource;
	GLKTextureInfo *mDetailTexture;
	GLKTextureInfo *mLightTexture;
}

static GLKTextureInfo *loadTexture(NSString *filename)
{
	if(filename == nil)
		return nil;

	NSString *path = [[NSBundle bundleForClass:[HillsGLRenderer class]] pathForResource:filename.stringByDeletingPathExtension ofType:filename.pathExtension];

	return [GLKTextureLoader textureWithContentsOfFile:path options:@{@"GLKTextureLoaderGenerateMipmaps": @YES} error:NULL];
}

static void loadMatrix(matrix_float4x4 matrix)
{
	glLoadMatrixf((const GLfloat *)&matrix);
}

- (void)setViewportRect:(NSRect)bounds
{
    glViewport((GLfloat)bounds.origin.x, (GLfloat)bounds.origin.y, (GLfloat)bounds.size.width, (GLfloat)bounds.size.height);

    glMatrixMode( GL_PROJECTION );
    loadMatrix(HillsPerspective( 30, bounds.size.width / bounds.size.height, 0.1, 1000.0 ));

    glMatrixMode( GL_MODELVIEW );
    glLoadIdentity();
}

- (void)renderScene:(Scene *)scene
{
	HillsFrame frame = [scene nextFrame];

    glEnable( GL_DEPTH_TEST );
    glDisable (GL_LIGHTING);

	if(frame.fog)
	{
		glEnable (GL_FOG);
		glFogi (GL_FOG_MODE, GL_EXP2);
		glFogfv (GL_FOG_COLOR, frame.fogColour);
		glFogf (GL_FOG_DENSITY, (GLfloat) frame.fogDensity);
		glHint (GL_FOG_HINT, GL_NICEST);
	}
	else
	{
		glDisable (GL_FOG);
	}
	
    // Set up texturing parameters.
    glTexEnvf( GL_TEXTURE_ENV, GL_TEXTURE_ENV_MODE, GL_MODULATE );
    glEnable( GL_TEXTURE_2D );

    // Clear the framebuffer.
    glClearColor( 0, 0, 0, 0 );
    glClear( GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT );
    
	glDisable(GL_CULL_FACE);

	// Both matrices below replace the modelview outright, so this saves the
	// identity that setViewportRect: left there.
	glPushMatrix();

	loadMatrix(simd_mul(frame.view, frame.terrainModel));
	[self drawTerrain:[scene heightField] wireframe:frame.wireframe];

	if(!frame.wireframe)
	{
		loadMatrix(simd_mul(frame.view, frame.skyModel));
		[self drawSky:[scene skyDome]];
	}

	glPopMatrix();
	
    // Flush out any unfinished rendering before swapping.
    glFinish();
}

- (void)drawTerrain:(HeightField *)heightField wireframe:(BOOL)wireframe
{
	// The textures belong to a height field for its whole life; the mesh can
	// be rebuilt under them.
	if(heightField != mTextureSource)
	{
		mDetailTexture = loadTexture([heightField detailTextureName]);
		mLightTexture = loadTexture([heightField lightTextureName]);
		mTextureSource = heightField;
	}

    if (mTerrainCompiled && heightField == mTerrainSource
		&& [heightField geometryGeneration] == mTerrainGeneration && wireframe == mTerrainWireframe)
	{
        glCallList (kTerrainList);
        return;
    }

	if(mTerrainCompiled)
		glDeleteLists (kTerrainList, 1);

	mTerrainCompiled = YES;
	mTerrainSource = heightField;
	mTerrainGeneration = [heightField geometryGeneration];
	mTerrainWireframe = wireframe;

	const struct vertex *vertices = [heightField vertices];

	glNewList (kTerrainList, GL_COMPILE_AND_EXECUTE);

	if(wireframe)
	{
		glEnable (GL_POLYGON_OFFSET_LINE);
		glPolygonMode (GL_FRONT_AND_BACK, GL_LINE);
	}
	else
	{
		glEnable (GL_POLYGON_OFFSET_FILL);
		glPolygonMode (GL_FRONT_AND_BACK, GL_FILL);
	}

	glVertexPointer (3, GL_FLOAT, sizeof(struct vertex), &vertices[0].x);

	// Needs GL_ARB_multitexture
	// Texture Unit 0
	glActiveTextureARB (GL_TEXTURE0_ARB);
	glClientActiveTextureARB (GL_TEXTURE0_ARB);
	glEnable (GL_TEXTURE_2D);

	glTexCoordPointer (2, GL_FLOAT, sizeof(struct vertex), &vertices[0].u0);
	glBindTexture (GL_TEXTURE_2D, mDetailTexture.name);
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_REPEAT);	// change the default properites GLKit sets for wrapping
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_REPEAT);
	glEnableClientState (GL_TEXTURE_COORD_ARRAY);
	glEnableClientState (GL_VERTEX_ARRAY);

	// Texture Unit 1
	glActiveTextureARB(GL_TEXTURE1_ARB);
	glClientActiveTextureARB(GL_TEXTURE1_ARB);
	glEnable (GL_TEXTURE_2D);

	// Set up the blending of the 2 textures
	glTexEnvi(GL_TEXTURE_ENV, GL_TEXTURE_ENV_MODE, GL_MODULATE);

	glTexCoordPointer (2, GL_FLOAT, sizeof(struct vertex), &vertices[0].u1);
	glBindTexture (GL_TEXTURE_2D, mLightTexture.name);
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_REPEAT);
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_REPEAT);
	glEnableClientState (GL_TEXTURE_COORD_ARRAY);
	glEnableClientState (GL_VERTEX_ARRAY);

	// Render the Terrain
	glDrawElements(GL_TRIANGLES, [heightField indexCount], GL_UNSIGNED_INT, [heightField indices]);

	// Switch off Texture Unit 1
	glDisable (GL_TEXTURE_2D);
	glDisableClientState (GL_VERTEX_ARRAY);
	glDisableClientState (GL_TEXTURE_COORD_ARRAY);

	// Half-switch off of Texture Unit 0
	glActiveTextureARB (GL_TEXTURE0_ARB);
	glClientActiveTextureARB (GL_TEXTURE0_ARB);
	glDisable(GL_TEXTURE_2D);
	glDisableClientState (GL_TEXTURE_COORD_ARRAY);
	glDisableClientState (GL_VERTEX_ARRAY);

	glEndList();
}

- (void)drawSky:(SkyDome *)skyDome
{
    if (mSkyCompiled && skyDome == mSkySource)
	{
        glCallList (kSkyList);
        return;
    }

	if(mSkyCompiled)
		glDeleteLists (kSkyList, 1);

	mSkyCompiled = YES;
	mSkySource = skyDome;

	const SKYDOME_VERTEX *vertices = [skyDome vertices];
	int count = [skyDome vertexCount];

	glNewList (kSkyList, GL_COMPILE_AND_EXECUTE);

	glShadeModel(GL_SMOOTH);    
	glBegin(GL_TRIANGLE_STRIP);
	
	int i;
	for (i=0; i < count; i++)
	{
		float colour[3];
		SkyDomeColour(vertices[i].z, colour);
		
		glColor3f(colour[0], colour[1], colour[2]);
		glVertex3f(vertices[i].x, vertices[i].y, vertices[i].z);
	}

	glColor3f(1.0f, 1.0f, 1.0f);
	glEnd();

	glEndList();
}

- (void)dealloc
{
	if(mTerrainCompiled)
		glDeleteLists (kTerrainList, 1);

	if(mSkyCompiled)
		glDeleteLists (kSkyList, 1);
}

@end
