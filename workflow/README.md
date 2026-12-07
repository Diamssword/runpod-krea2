# Workflows for the RunPod worker

`*_t2i.json` / `Krea2 - Multi Reference.json` are ComfyUI **frontend/editor
workflows**. They contain subgraph definitions and are useful for opening and
editing the graph in ComfyUI, but the RunPod worker expects the **API-format
prompt graph** under `input.workflow`.

## Files

| File | Use |
|---|---|
| `image_krea2_turbo_t2i.json` | UI workflow for the pixel-art pipeline |
| `workflow_api.json` | API graph for the pixel-art pipeline |
| `Krea2 - Multi Reference.json` | UI workflow for reference mixing (2–3 images) |
| `workflow_api_refmix.json` | API graph for reference mixing |

To regenerate an API graph: open the UI workflow in a ComfyUI version that
supports its nodes, confirm it loads without missing nodes, then use
**Workflow → Export (API)**. Do not pass a UI workflow as `input.workflow`.

## Reference-mix workflow

It uses only core nodes:

- `TextEncodeQwenImageEditPlus` — takes `image1`/`image2` (and optional
  `image3`) plus the prompt, which refers to them as `Picture 1`, `Picture 2`...
- `FluxKontextMultiReferenceLatentMethod` — `index_timestep_zero`
- `LoraLoaderModelOnly` — `krea2_style_reference.safetensors`

The Dockerfile downloads that LoRA and copies both graphs to `/opt/krea2/`.

### Input images on RunPod

`input.images` **uploads** files to ComfyUI's `input/` directory; it does not
rewrite the workflow. Set each `LoadImage` node's `image` field to the same
`name` you send:

```json
{
  "input": {
    "workflow": { "...": "..." },
    "images": [
      { "name": "subject.png", "image": "data:image/png;base64,..." },
      { "name": "style.png",   "image": "data:image/png;base64,..." }
    ]
  }
}
```

Then in the API graph:

```json
"5": { "class_type": "LoadImage", "inputs": { "image": "subject.png" } },
"6": { "class_type": "LoadImage", "inputs": { "image": "style.png" } }
```

For a third reference, add it to `input.images` and point `image3` of
`TextEncodeQwenImageEditPlus` at a `LoadImage` node using that name. The LoRA is
trained on 1–2 references; 2 is the sweet spot.

### Prompt

Name the images and say what to take from each:

> the subject and outfit from Picture 1, in the color palette, lighting and
> rendering style of Picture 2, clean sunlit studio, full-body shot
