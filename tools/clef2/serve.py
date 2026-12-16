"""Clef 2 behind Jev's /v1/systemone protocol, with the model card's own `joint_schema_model` loader.

The n-gram embedding table (about 20B of the 57B parameters) stays in CPU memory, as the card loads it; the rest runs
on the GPU. Requests that arrive while the model is busy are scored together in one forward pass (up to --max-batch).

    python3 tools/clef2/serve.py --model <Cloudflare/clef-2 snapshot> --name clef-2 --port 30002
"""

from __future__ import annotations

import argparse
import importlib.util
import sys
from http.server import ThreadingHTTPServer
from pathlib import Path


def _pplx_server():
    spec = importlib.util.spec_from_file_location("pplx_serve", Path(__file__).parents[1] / "pplx" / "serve.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def make_decide(model, processor, jsm, name: str, max_length: int):
    """Score a list of {state, questions} requests in one batch, answering each as `jsm.systemone` would."""
    import torch

    device = next(model.head.parameters()).device

    @torch.inference_mode()
    def decide(requests):
        single = isinstance(requests, dict)
        requests = [requests] if single else requests
        for r in requests:
            if not isinstance(r.get("questions"), dict) or not r["questions"]:
                raise ValueError("at least one question is required")
            for qid, q in r["questions"].items():
                if q.get("type") not in jsm.QUESTION_TYPES:
                    raise ValueError(f"{qid}: type must be noul, choice, or score")
                if q["type"] != "noul" and not q.get("criteria"):
                    raise ValueError(f"{qid}: criteria must not be empty")
        encoded = [jsm.encode_record(processor.tokenizer, {**r, "model": name}, max_length=max_length,
                                     processor=processor) for r in requests]
        logits = model(jsm.collate_records(encoded, processor.tokenizer.pad_token_id, device))
        out = []
        for r, enc, per_record in zip(requests, encoded, logits):
            answers = {q.question_id: jsm.systemone_answer(r["questions"][q.question_id],
                                                           dict(zip(q.option_ids, ql.float().softmax(-1).tolist())))
                       for q, ql in zip(enc.questions, per_record)}
            out.append({"answers": answers, "usage": {"input_tokens": len(enc.input_ids), "output_tokens": 0}})
        return out[0] if single else out

    return decide


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--model", required=True, help="local snapshot of Cloudflare/clef-2")
    ap.add_argument("--name", required=True)
    ap.add_argument("--port", type=int, required=True)
    ap.add_argument("--max-batch", type=int, default=8)
    ap.add_argument("--max-length", type=int, default=16384)
    args = ap.parse_args()
    sys.path.insert(0, args.model)
    import joint_schema_model as jsm

    model, processor = jsm.load_release_model(args.model, device="cuda", offload_ngram_to_cpu=True)
    pplx = _pplx_server()
    errors = (ValueError,)
    batcher = pplx.Batcher(make_decide(model, processor, jsm, args.name, args.max_length), errors, args.max_batch)
    print(f"serving {args.name} on :{args.port} (batches of up to {args.max_batch})", flush=True)
    ThreadingHTTPServer(("127.0.0.1", args.port), pplx.make_handler(batcher, args.name, errors)).serve_forever()


if __name__ == "__main__":
    main()
