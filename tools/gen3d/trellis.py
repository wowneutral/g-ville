import sys, shutil, os
from gradio_client import Client, handle_file
name = sys.argv[1]
c = Client('trellis-community/TRELLIS', token=os.environ['HF_TOKEN'])
try: c.predict(api_name='/start_session')
except Exception as e: print('session', e)
img = c.predict(image=handle_file(name + '.png'), api_name='/preprocess_image')
r = c.predict(image=handle_file(img if isinstance(img, str) else img['path']), multiimages=[], seed=0, ss_guidance_strength=7.5, ss_sampling_steps=12, slat_guidance_strength=3.0, slat_sampling_steps=12,
              multiimage_algo='stochastic', mesh_simplify=0.9, texture_size=1024, api_name='/generate_and_extract_glb')
print(r)
glb = r[2] if r[2] else r[1]
shutil.copy(glb, name + '.glb'); print('saved', name + '.glb', os.path.getsize(name + '.glb'))
