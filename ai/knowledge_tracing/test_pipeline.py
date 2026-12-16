"""End-to-end check on generated data in EdNet's file format. Not a source of metrics."""

import random
import zipfile

import numpy as np
import torch

import preprocess
import train
from app.services.kt_model import Interaction, KTModel, encoder_inputs, sequence_features


def make_archives(folder, learners=60):
    rng = random.Random(0)
    tags = [f"{i};{i + 1}" for i in range(6)]
    with zipfile.ZipFile(folder / "contents.zip", "w") as archive:
        rows = [f"q{i},b{i},e{i},a,1,{tags[i % 6]},0" for i in range(30)] + ["q99,b99,e99,a,1,-1,0"]
        header = "question_id,bundle_id,explanation_id,correct_answer,part,tags,deployed_at"
        archive.writestr("contents/questions.csv", "\n".join([header, *rows]))
    with zipfile.ZipFile(folder / "kt1.zip", "w") as archive:
        for user in range(learners):
            ability = [rng.random() for _ in tags]
            rows = ["timestamp,solving_id,question_id,user_answer,elapsed_time"]
            for step in range(40):
                q = rng.randrange(30)
                answer = "a" if rng.random() < ability[q % 6] else "b"
                rows.append(f"{1_500_000_000_000 + step // 2 * 60_000},{step // 2},q{q},{answer},1000")
            rows.append("1600000000000,98,q99,a,1000")
            rows.append("1600000000000,99,q1,,1000")
            archive.writestr(f"KT1/u{user}.csv", "\n".join(rows))
        archive.writestr("KT1/u999.csv", "timestamp,solving_id,question_id,user_answer,elapsed_time\n1,1,q1,a,1")


def test_features_never_see_the_same_or_later_groups():
    items = [Interaction("s", True, i, i // 2) for i in range(8)]
    before, contexts = sequence_features(items)
    flipped = items[:4] + [i._replace(correct=False) for i in items[4:]]
    after, _ = sequence_features(flipped)
    assert contexts.tolist() == [0, 0, 2, 2, 4, 4, 6, 6]
    assert np.array_equal(before[:6], after[:6])
    assert not np.array_equal(before[6:], after[6:])


def test_pipeline(tmp_path):
    make_archives(tmp_path)
    data, out = tmp_path / "data", tmp_path / "out"
    preprocess.main(["--kt1", str(tmp_path / "kt1.zip"), "--contents", str(tmp_path / "contents.zip"), "--out", str(data)])
    arrays = dict(np.load(data / "ednet_kt1.npz"))
    assert len(set(arrays["users"])) == 60 and "u999" not in arrays["users"]
    assert set(arrays["lengths"]) == {40}
    assert {s: int((arrays["split"] == s).sum()) for s in ("train", "val", "test")} == {"train": 48, "val": 6, "test": 6}

    train.main(["--data", str(data), "--out", str(out), "--source", "synthetic", "--epochs", "2", "--seeds", "0"])
    assert (out / "REPORT.md").exists() and (out / "loss.png").exists()

    # The backend's numpy forward pass must match PyTorch.
    exported = KTModel(out / "kt_model.npz")
    model = train.SkillAgnosticDKT()
    model.load_state_dict({k: torch.from_numpy(v) for k, v in exported.w.items() if k != "feature_names"})
    learner = train.load_split(arrays, "test")[0]
    queries, contexts, correct = learner
    states = exported.hidden_states(encoder_inputs(queries, correct))
    np.testing.assert_allclose(exported.head(states[contexts], queries), train.predict(model, [learner], "cpu"), atol=1e-5)
