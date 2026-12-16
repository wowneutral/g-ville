import os, sys, shutil
from gradio_client import Client
c = Client('black-forest-labs/FLUX.1-schnell', token=os.environ['HF_TOKEN'])
name, prompt = sys.argv[1], sys.argv[2]
r = c.predict(prompt=prompt, seed=int(sys.argv[3]) if len(sys.argv) > 3 else 7, randomize_seed=False, width=768, height=1024, num_inference_steps=4, api_name='/infer')
p = r[0]['path'] if isinstance(r[0], dict) else r[0]
shutil.copy(p, name + '.webp'); print(name, p)
