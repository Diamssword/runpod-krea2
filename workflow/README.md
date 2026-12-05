# Workflow export required for Serverless

`image_krea2_turbo_t2i.json` is the ComfyUI **frontend/editor workflow**. It contains subgraph definitions and is useful for opening/editing the graph in ComfyUI, but RunPod worker-comfyui expects the **API-format prompt graph** under `input.workflow`.

1. Open the supplied JSON in a ComfyUI version that supports its subgraphs and Krea-2 nodes.
2. Confirm the graph loads without missing nodes.
3. In ComfyUI, choose **Workflow → Export (API)**.
4. Save the resulting file as `workflow/workflow_api.json` in this project.
5. Use that file with `client/submit.py` or pass its JSON as `input.workflow` to the RunPod endpoint.

Do not rename the original UI workflow and pass it directly as the API workflow; the formats are different.
