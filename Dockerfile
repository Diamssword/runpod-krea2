# RunPod Serverless ComfyUI worker.
# Pin the worker release so rebuilds are reproducible; update deliberately.
FROM runpod/worker-comfyui:5.10.0-base
RUN comfy --skip-prompt --workspace /comfyui update all

# Install ComfyUI Dynamic VRAM management dependency
RUN /opt/venv/bin/python -m pip install --no-cache-dir --upgrade \
    comfy-aimdo==0.6.0 \
    comfy-kitchen==0.2.42

RUN cd /comfyui && \
    python main.py --cpu --listen 127.0.0.1 --port 8188 \
    > /tmp/comfyui-startup.log 2>&1 & \
    PID=$!; \
    sleep 90; \
    kill $PID 2>/dev/null || true; \
    wait $PID 2>/dev/null || true; \
    cat /tmp/comfyui-startup.log; \
    grep -q "To see the GUI go to:" /tmp/comfyui-startup.log

# Verify that the missing module is available
RUN python -c "import comfy_aimdo.storage; print('Comfy AimDo storage: OK')"

# The only third-party custom node in the pixel-art workflow.
# BiRefNet background-removal nodes are part of ComfyUI core in this workflow.
# The multi-reference workflow only uses core Krea 2 nodes.
#RUN comfy-node-install https://github.com/envy-ai/ComfyUI-Krea2-Pixel-Art-Refiner
# Install Krea 2 Pixel Art Refiner directly
RUN git clone --depth 1 \
    https://github.com/envy-ai/ComfyUI-Krea2-Pixel-Art-Refiner.git \
    /comfyui/custom_nodes/krea2_pixel_art_refiner

# Install into the SAME Python environment used by the RunPod worker
RUN /opt/venv/bin/python -m pip install --no-cache-dir \
    -e /comfyui/custom_nodes/krea2_pixel_art_refiner

# Verify dependencies and node module using the runtime Python
RUN /opt/venv/bin/python -c \
    "import cv2; print('OpenCV OK:', cv2.__version__)"

# Verify that the node's Python module actually imports
RUN cd /comfyui && /opt/venv/bin/python -c \
    "import sys; sys.path.insert(0, '/comfyui/custom_nodes/krea2_pixel_art_refiner'); import nodes; print('Krea2PixelArtRefiner:', nodes.Krea2PixelArtRefiner)"

RUN comfy model download --url https://huggingface.co/Comfy-Org/Krea-2/resolve/main/diffusion_models/krea2_turbo_fp8_scaled.safetensors --relative-path models/diffusion_models --filename krea2_turbo_fp8_scaled.safetensors

RUN comfy model download --url https://huggingface.co/Comfy-Org/Krea-2/resolve/main/text_encoders/qwen3vl_4b_fp8_scaled.safetensors --relative-path models/text_encoders --filename qwen3vl_4b_fp8_scaled.safetensors

RUN comfy model download --url https://huggingface.co/Comfy-Org/Krea-2/resolve/main/vae/qwen_image_vae.safetensors --relative-path models/vae --filename qwen_image_vae.safetensors

RUN comfy model download --url https://huggingface.co/e-n-v-y/Krea-2-Pixel-Art/resolve/main/k2-pixel128.safetensors --relative-path models/loras --filename k2-pixel128.safetensors
RUN comfy model download --url https://huggingface.co/e-n-v-y/Krea-2-Pixel-Art/resolve/main/k2-pixel64.safetensors --relative-path models/loras --filename k2-pixel64.safetensors
RUN comfy model download --url https://huggingface.co/e-n-v-y/Krea-2-Pixel-Art/resolve/main/k2-pixel32.safetensors --relative-path models/loras --filename k2-pixel32.safetensors

# Style-reference LoRA for the multi-reference workflow (Picture 1 / Picture 2 mixing).
RUN comfy model download --url https://huggingface.co/Comfy-Org/Krea-2/resolve/main/loras/krea2_style_reference.safetensors --relative-path models/loras --filename krea2_style_reference.safetensors

RUN comfy model download --url https://huggingface.co/Comfy-Org/BiRefNet/resolve/main/background_removal/birefnet.safetensors --relative-path models/background_removal --filename birefnet.safetensors

# Keep the UI workflows inside the image for reference/documentation.
COPY workflow/image_krea2_turbo_t2i.json /opt/krea2/image_krea2_turbo_t2i.json
COPY ["workflow/Krea2 - Multi Reference.json", "/opt/krea2/Krea2 - Multi Reference.json"]

# Flattened API graph submitted by the RunPod client (input.workflow).
COPY workflow/workflow_api_refmix.json /opt/krea2/workflow_api_refmix.json

# The updated ComfyUI must expose the core reference nodes used by that graph.
# Diagnose and verify the core reference nodes using the runtime Python.
RUN cd /comfyui && /opt/venv/bin/python -c \
    "import sys, traceback, importlib; \
     print('Python:', sys.executable); \
     print('ComfyUI revision:'); \
     import subprocess; \
     subprocess.run(['git', 'rev-parse', 'HEAD'], check=False); \
     print('Testing Qwen reference node...'); \
     qwen = importlib.import_module('comfy_extras.nodes_qwen'); \
     print('Qwen module:', qwen.__file__); \
     print('Qwen node:', qwen.TextEncodeQwenImageEditPlus.__name__); \
     print('Testing Flux reference node...'); \
     flux = importlib.import_module('comfy_extras.nodes_flux'); \
     print('Flux module:', flux.__file__); \
     print('Flux node:', flux.FluxKontextMultiReferenceLatentMethod.__name__); \
     print('SUCCESS: Both Krea2 reference nodes available.')"

# Fail fast if the reference LoRA did not land in the image.
RUN test -s /comfyui/models/loras/krea2_style_reference.safetensors
