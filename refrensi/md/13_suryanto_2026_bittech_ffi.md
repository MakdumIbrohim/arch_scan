# Source: 4284+-+Article+Engel+(2265-2278).pdf

Bit-Tech (Binary Digital - Technology)
Vol.9, No.2, December 2026
Available online at: http://jurnal.kdi.or.id/index.php/bt

Empirical Evaluation of HNSW, Exact kNN, and BM25 for On-Device Search in
Flutter
Suryanto1), Mychael Maoeretz Engel2)*
1)2)

Informatics, School of Information Technology, Universitas Ciputra, Surabaya, Indonesia

1)suryanto01@student.ciputra.ac.id
2)mychael.engel@ciputra.ac.id

Article history:
Received 16 Sept 2026;
Revised 01 Oct 2026;
Accepted 22 Oct 2026;
Available online 10 Dec 2026
Keywords:
Approximate Nearest Neighbor
BM25
Flutter
HNSW
On-Device Retrieval

Abstract
Mobile applications increasingly embed semantic search, yet retrieval-index
selection relies largely on server-class benchmarks. This study reports an endto-end systems benchmark of three retrieval strategies deployed within a single
Flutter application: ObjectBox’s native HNSW, exhaustive exact k-NN in AOTcompiled Dart, and BM25 via SQLite FTS5. The known-target movie retrieval
task uses 50 manually written paraphrase queries, each labelled with one TMDB
target, with precomputed all-MiniLM-L6-v2 embeddings for dense retrieval.
Measurements used one Samsung Galaxy A73 5G in Flutter profile mode,
default HNSW parameters, a nested 1,000–10,000-record series, and an
independently constructed 100-record condition. Approximation fidelity
(Recall@10 against exact k-NN) and known-target effectiveness (Hit@10,
MRR) were evaluated separately, alongside median and 95th-percentile latency
and incremental proportional set size (PSS). HNSW was fastest throughout,
reaching 0.207 ms median latency at 10,000 records, versus 22.400 ms for exact
k-NN and 47.350 ms for BM25. HNSW followed an approximately logarithmic
empirical trend, whereas exact k-NN grew approximately linearly. Across the
nested series, HNSW Recall@10 declined from 0.8924 to 0.8275. Sequential
ObjectBox/HNSW loading added 162.59 MB of PSS at 10,000 records. From
1,000 records onward, BM25 achieved the highest Hit@10 and MRR, reaching
0.7400 and 0.5073 at 10,000 records, versus HNSW’s 0.5533 and 0.4012. At
this tier, 85.1% of HNSW’s Hit@10 shortfall was shared with exact k-NN,
indicating that approximation alone cannot explain reduced known-target
effectiveness. Strategy selection therefore remains a conditional, multi-objective
decision governed by latency and memory budgets and the application’s
relevance definition.

I. INTRODUCTION
Mobile applications increasingly support search and recommendation over unstructured content such as
product descriptions, user reviews, notes, and media synopses. Many of these functions still rely on cloud services,
requiring data transmission to remote infrastructure and creating dependence on network availability, variable
communication latency, and external processing resources [1]. On-device processing offers an alternative by
executing computation locally, reducing reliance on connectivity, improving privacy because user data can remain
on the device, and maintaining functionality under offline or limited-connectivity conditions [2]. These
advantages are particularly relevant for mobile applications that must remain responsive while operating under
constrained memory, computation, storage, and energy budgets. However, moving retrieval from servers to
consumer devices changes the engineering problem: a method that performs well on server-class hardware may
not provide the most appropriate balance of latency, memory use, retrieval fidelity, and task effectiveness when
embedded in a mobile application.
Retrieval over unstructured text also requires a choice between lexical and dense semantic representations.
Traditional lexical retrieval depends on term overlap and can suffer from vocabulary mismatch when a query and
a relevant document express similar meaning using different words [3]. Dense retrieval addresses this limitation
by mapping queries and documents into a shared vector space in which semantic similarity can be estimated
without direct lexical overlap, and such approaches have shown strong performance in open-domain retrieval

ISSN 2622-2728 (online) 2622-271X (print) © 2026 The Authors. Published by Komunitas Dosen Indonesia.
This is an open access article under the CC BY-SA 4.0 license (http://creativecommons.org/licenses/by/4.0/)
https://doi.org/10.32877/bt.v9i2.4284

Suryanto & Mychael Maoeretz Engel
bit-Tech, 2026, 9 (2), 2266

settings [4]. Sentence encoders based on pretrained transformer models make this approach practical by producing
compact vector representations that can be precomputed for document collections [5]. Nevertheless, dense
representations do not remove the retrieval-system design problem. Once documents have been embedded, a
mobile application must still decide whether to search vectors exhaustively, use an approximate index, or employ
a lexical alternative with different computational and memory characteristics.
Approximate Nearest Neighbor (ANN) methods reduce the cost of exhaustive vector search by trading some
retrieval fidelity for lower query cost. Hierarchical Navigable Small World (HNSW) is a widely used graph-based
ANN approach that enables efficient navigation through high-dimensional vector spaces [6]. Most evidence about
HNSW, however, has been established in server-oriented environments with abundant memory, native execution,
and large-scale infrastructure [7]. Recent work on embedded and on-device vector retrieval has begun to address
tighter memory budgets through disk-resident and updateable designs [8], while edge-oriented studies indicate
that graph-based ANN performance is sensitive to hardware and implementation constraints [9]. These findings
suggest that server-side results cannot simply be assumed to transfer to a cross-platform mobile runtime. More
importantly, the scientific question extends beyond whether HNSW is fast: mobile deployment requires
understanding how corpus growth changes the joint trade-off among response latency, resident memory,
approximation fidelity, and task-level retrieval effectiveness.
Comparative ANN research has evaluated HNSW alongside other approximate search techniques, focusing
on recall–throughput trade-offs and parallel scalability [10]. Such comparisons do not directly establish the
relative suitability of HNSW, exhaustive vector search, and lexical BM25 within a mobile application. Established
ANN evaluation commonly measures approximate search against exact nearest-neighbour ground truth through a
recall–latency trade-off [11]. Such evaluation determines whether an ANN index preserves the neighbourhood
defined by a vector representation, but it does not establish whether that neighbourhood contains the document a
user actually intends to retrieve. Conversely, task-level effectiveness can be influenced by query formulation,
document construction, representation quality, lexical matching, and the relevance protocol itself. Therefore,
ANN fidelity and retrieval effectiveness should be evaluated as distinct outcomes rather than combined under a
single notion of retrieval quality.
This study investigates on-device retrieval through a known-target movie search benchmark implemented
within a single Flutter application, where each manually constructed natural-language query corresponds to one
predetermined target movie. The evaluation compares three deployable strategies—approximate dense retrieval
using ObjectBox HNSW, exhaustive exact k-NN implemented in AOT-compiled Dart, and lexical BM25 retrieval
through SQLite FTS5—across increasing corpus sizes on the same physical-device environment. Because the
methods rely on different production-relevant execution paths, the study is framed as an end-to-end systems
benchmark rather than an implementation-neutral algorithmic comparison. The analysis focuses on how corpus
growth affects retrieval latency, memory consumption, HNSW fidelity relative to exact dense retrieval, and
known-target effectiveness measured through Hit@10 and MRR, without collapsing these dimensions into a
single ranking. The main contribution therefore extends beyond evaluating a specific Flutter/ObjectBox stack by
separating approximation fidelity from known-target retrieval effectiveness and examining how both interact with
latency and memory constraints, thereby positioning retrieval-strategy selection as a multi-objective systems
problem under realistic mobile deployment conditions.
II. LITERATURE REVIEW
Research on approximate nearest-neighbor (ANN) retrieval has expanded substantially, but the transferability
of existing findings to mobile deployment remains uncertain because evaluation conditions differ markedly in
hardware, runtime, corpus scale, and measurement boundaries. Most benchmark studies assume server-class
processors, abundant memory, native execution, and in-memory indexes, whereas an on-device application must
operate within tighter computational and memory constraints while sharing resources with the user interface and
other application components. Consequently, evaluating embedded retrieval requires more than comparing query
speed; it also requires distinguishing approximation fidelity, task-level retrieval effectiveness, and deployment
cost under the actual execution environment.
Methodological conventions for ANN evaluation were formalized by ANN-Benchmarks, which compares
recall against throughput across parameter configurations while using brute-force nearest-neighbor search as exact
ground truth [12]. Controlled comparisons of graph-based ANN algorithms have similarly demonstrated strong
recall–latency trade-offs, although these gains can require substantial memory and depend on graph construction
and search parameters [13]. These studies provide important methodological foundations, particularly the use of
exact search as a fidelity reference and parameter-sensitive performance evaluation. However, their serveroriented settings do not directly address how ANN behavior changes when the index is embedded within a
resource-constrained mobile application, nor do they determine whether high fidelity to vector-space neighbors
translates into better task-level retrieval.
Recent vector-database research broadens evaluation beyond latency by emphasizing indexing cost, update
behavior, storage, and operational constraints [14]. Proximity-graph design remains an active problem because

Suryanto & Mychael Maoeretz Engel
bit-Tech, 2026, 9 (2), 2267

improvements in search efficiency must be balanced against guarantees on returned neighbors and configurationdependent accuracy [15]. HNSW has also been studied as a memory-resident structure whose persistence and
durability require additional systems engineering [16]. Comparative evaluations of Chroma, Qdrant, and FAISS
consider insertion, query, and storage behavior, but are typically conducted on high-memory hosts rather than
consumer mobile devices [17]. Resource-constrained container experiments further show that limiting CPU and
memory can substantially change the apparent advantages of competing vector systems [18], while hardware
architecture itself can affect vector-search performance [19]. Collectively, this evidence shows that retrieval
performance is inseparable from runtime context, but differences in memory accounting, index configuration, and
measurement boundaries limit direct transfer to mobile applications.
Studies on resource-constrained retrieval provide a closer reference point. Range-filtered ANN search has
been evaluated in a resource-limited Ubuntu virtual machine using metrics that include index construction time,
query latency, recall, and memory overhead [20]. However, these experiments rely on native libraries and
hardware environments that differ from cross-platform mobile application stacks. On-device recommendation
research addresses resource constraints through alternative strategies, such as compressing embedding tables to
enable session-based recommendation on smartphones, but does not investigate retrieval-index selection or the
distinction between approximate and exact search [21]. Thus, current edge and mobile studies address resource
efficiency without fully connecting ANN fidelity to downstream retrieval effectiveness.
This distinction becomes particularly important when lexical and dense retrieval are compared. Sparse and
dense methods often retrieve complementary document sets, and their efficiency–effectiveness trade-off can vary
by query rather than consistently favoring dense representations [22]. Accordingly, BM25 should not be treated
merely as a weak lexical baseline, especially in known-target retrieval where discriminative terms may remain
informative even when queries are paraphrased. Deployment context further complicates comparison because
cross-platform applications such as Flutter can exhibit different runtime behavior from functionally equivalent
native Android implementations [23]. Therefore, conclusions derived from standalone retrieval libraries cannot
automatically be generalized to complete mobile software stacks.
The resulting research gap is both methodological and deployment-oriented. Existing studies typically
examine ANN fidelity, vector-system performance, constrained hardware, or sparse–dense effectiveness
separately, while rarely evaluating latency, memory consumption, approximation fidelity, and known-target
effectiveness together within the same on-device runtime. The scientific contribution of the present study therefore
extends beyond combining HNSW, exact k-NN, and BM25 in Flutter. It explicitly separates fidelity to the exact
dense neighborhood from effectiveness in retrieving a predetermined task-level target and examines how these
dimensions interact with resource costs as corpus size increases. This multi-objective perspective provides a
reusable framework for evaluating embedded retrieval systems rather than relying solely on implementationspecific rankings.
III. METHODS
This study adopts a quantitative experimental design based on head-to-head benchmarking of three on-device
retrieval strategies executed within a single Flutter application: approximate nearest-neighbour search using
ObjectBox’s native HNSW index, exact brute-force k-NN implemented in Dart, and BM25 lexical retrieval using
SQLite FTS5. All three strategies execute on the same physical Android device, against the same corpus, within
the same application process, which removes hardware and network differences between conditions. Because each
strategy runs through its own production execution path (native C++ via FFI for HNSW, AOT-compiled Dart for
exact k-NN, and the SQLite engine for BM25), measured differences reflect the complete deployable
implementation of each strategy rather than the retrieval algorithm in isolation; the study is therefore an end-toend systems benchmark. To ensure objectivity and reproducibility, the entire measurement procedure is automated
inside the application: dataset loading, index preparation, query execution, timing, metric computation, and result
export are performed by a single benchmark orchestrator with no manual intervention between conditions.
The overall flow of this automated procedure is illustrated in Figure 1. Each iteration corresponds to one
dataset size tier. The flow begins from a clean process state at which a baseline memory checkpoint is recorded,
then proceeds through three preparation stages: ObjectBox corpus loading, which constructs the HNSW index on
insert; exact k-NN candidate-set materialisation; and FTS5 table population each followed by its own memory
checkpoint, so that memory growth is attributed to a specific stage rather than reported as a single opaque delta.
The flow then enters the Query Phase, in which every query in the fixed evaluation set is executed against all three
retrieval strategies under an identical repeated-timing protocol. Latency samples and retrieval rankings are
captured per query per strategy, and all collected data are exported in long format for aggregation and analysis.

Suryanto & Mychael Maoeretz Engel
bit-Tech, 2026, 9 (2), 2268

Fig. 1 The overall flow of the on-device benchmarking procedure across five dataset size tiers.

A. Environment and Experimental Equipment
All reported measurements were obtained on a single physical Android device: a Samsung Galaxy A73 5G
(model SM-A736B/DS) powered by a Qualcomm Snapdragon 778G 5G system-on-chip, with 8 GB of RAM,
running Android 16. The application was compiled in Flutter profile mode, which uses ahead-of-time compilation
identical to a release build while retaining the instrumentation hooks required for measurement; JIT-compiled
debug builds were excluded, as their unrepresentative Dart execution speed would distort any comparison against
a natively compiled index.
Emulator runs were excluded from the reported data on methodological grounds rather than convenience.
ObjectBox maintains its HNSW index in native C++ memory outside the Dart heap via FFI, and emulated memory
accounting does not faithfully reflect the resident footprint of that allocation.
The application was built with Flutter 3.35.6 (Dart SDK ≥ 3.9.2). Vector storage and approximate search were
provided by ObjectBox 5.x through the objectbox and objectbox_flutter_libs packages, whose HNSW
implementation executes as native C++ via FFI. Lexical retrieval was provided by SQLite FTS5 through the
sqlite3 2.4.x and sqlite3_flutter_libs packages, operating as an independent embedded database instance alongside
the ObjectBox store. Process-level memory was read through a Kotlin MethodChannel. No network access occurs
during measurement; all corpora and query vectors are bundled as application assets and loaded from local storage,
so measured latency reflects on-device computation exclusively.
B. Research Material for Corpus Construction and Embedding Pipeline
The corpus was derived from The Movie Database (TMDB). A discovery crawl over 500 result pages of the
TMDB discover/movie endpoint produced 10,000 movie references, for each of which a full detail record was
subsequently retrieved. Because TMDB’s paginated discovery endpoint returns partially overlapping result sets,
159 duplicate entries are present in the full 10,000-record collection, corresponding to a duplication rate of 1.6%
and yielding 9,841 unique documents. Both figures records ingested and unique documents are reported per tier
in Table 2, and results are interpreted against the ingested count, which is the quantity actually indexed and
searched by all three strategies.
Each detail record was rendered into a single natural-language document combining title, overview, genre
labels, tagline, and original language, so that the embedded representation carries the descriptive content a user
would plausibly search against. Documents were encoded with the sentence-transformers/all-MiniLM-L6-v2
model, producing 384-dimensional dense vectors with L2 normalisation applied at encoding time. Normalisation
was verified empirically on the shipped assets: embedding norms fall within 1.0 ± 2 × 10⁻⁷ across all tiers. Before
bundling, every vector component was round-tripped through IEEE-754 single precision so that the values
observed by the Dart runtime are bit-identical to those stored in ObjectBox’s float-vector property, eliminating
precision drift as a source of ranking discrepancy between strategies.
Five dataset size tiers were prepared, summarised in Table 1. The four larger tiers are strictly nested prefixes
of a single ordered corpus-the 1k tier is a prefix of the 3k tier, which is a prefix of the 5k tier, which is a prefix of

Suryanto & Mychael Maoeretz Engel
bit-Tech, 2026, 9 (2), 2269

the 10k tier, so that scaling behaviour is observed over a growing superset rather than over independently drawn
samples. The 100-record tier was generated independently, comprising the 50 evaluation targets together with 50
distractor documents, in order to guarantee that every relevance target is present at the smallest scale; Hit@10 and
Mean Reciprocal Rank are undefined for a target absent from the corpus. Because targets constitute half of this
tier, the 100-record condition is treated throughout as an independent experimental condition rather than as a
smaller instance of the nested series, and its relevance metrics are not compared directly against the larger tiers.
Each tier is bundled as a single JSON asset containing, per record, the TMDB identifier, title, overview, genre
string, and embedding; the identical asset populates both the ObjectBox store and the FTS5 table, guaranteeing
that the semantic and lexical strategies index exactly the same documents.
Tier
100

Records Ingested
100

1,000
3,000
5000
10,000

1,000
3,000
5,000
10,000

TABLE 1
DATASET SIZE TIERS USED IN THE BENCHMARK
Unique Documents
Duplicate Rate
Evaluation Target Presents
100
0.0%
50/50
992
2,974
4,942
9,841

0.8%
0.9%
1.2%
1.6%

50/50
50/50
50/50
50/50

Construction
Independent (targets
+ distractors)
Ordered prefix
Ordered prefix
Ordered prefix
Ordered prefix

C. Evaluation Query Set and Ground Truth
Evaluation uses a fixed set of 50 natural-language queries. Each query is a hand-written descriptive paraphrase
of a known target film. For example, the query for Gladiator describes its plot without the title or any proper noun
from the film and is paired with that film's TMDB identifier as its relevance label. The set spans a broad genre
distribution and mixes widely known titles with obscure ones, so that retrieval quality is not measured solely on
documents whose vocabulary is easy to guess. All queries were written by the first author with access to the
TMDB overview of each target and were not independently reviewed before benchmarking. Queries avoid titles,
character names, and other proper nouns in order to reduce direct lexical cues, but they were not designed to
eliminate all shared vocabulary, because plot-essential content words cannot be paraphrased away without
changing the described film. Query–target lexical overlap is therefore quantified after construction rather than
assumed, and the complete query set with target labels is released with the reproducibility package. All 50 targets
are present in all five dataset tiers, so relevance metrics are defined at every scale.
Query texts were encoded with the same model and normalisation setting used for the corpus, producing query
vectors in the same 384-dimensional space. Query embeddings are stored as a separate asset and joined to query
texts at load time on query identifier, with the loader asserting agreement of both the query identifier and the
TMDB identifier across the two files; a mismatch aborts the run rather than silently mispairing a vector with a
label. Query vectors are externally generated paraphrase embeddings rather than any corpus record’s own vector,
so no self-match exclusion is required; the target document is the correct answer, not a degenerate one.
Two distinct notions of correctness are applied. For retrieval fidelity, ground truth is the exact k-NN top-K
result set for the same query vector against the same corpus, computed exhaustively; approximate retrieval is
scored against it. For retrieval relevance, ground truth is the human-assigned target identifier, which is
independent of any retrieval strategy and therefore applies identically to the semantic and lexical conditions.
D. Retrieval Strategies Under Comparison
HNSW (approximate, native). HNSW was implemented through ObjectBox using a 384-dimensional floatvector property, with the index constructed incrementally during corpus insertion under ObjectBox's default graph
parameters (neighborsPerNode = 30, indexingSearchCount = 100, dot-product distance), and queried with
maxResultCount = 10, so that no additional search effort beyond k was requested. Each query was executed
through the nearest-neighbour API with 𝑘 = 10, returning ranked objects and their distance scores. The query
object was created and closed within each measured call to prevent query-plan state from being amortised across
repetitions.
The HNSW index used dot-product distance because all corpus and query embeddings were L2-normalised
during encoding. The relationship between dot-product and cosine similarity is defined in Equation (1), where
𝐴and 𝐵denote the query and document vectors, respectively. Both vectors belong to ℝ384 , while 𝜃denotes their
angular separation in the embedding space.
𝐴·B
cos θ = (‖A‖‖B‖)
(1)
Since the embeddings satisfy ∥ 𝐴 ∥=∥ 𝐵 ∥= 1, Equation (1) simplifies directly to Equation (2). Consequently,
ranking documents by dot product is equivalent to ranking them by cosine similarity in this experiment. This
equivalence ensures that the HNSW and exact vector-search conditions operate within the same similarity space.

Suryanto & Mychael Maoeretz Engel
bit-Tech, 2026, 9 (2), 2270

cos θ = 𝐴 · B

(2)

HNSW known-target effectiveness can fall below unity for two distinguishable reasons. An approximation
shortfall occurs when exhaustive exact k-NN retrieves the labelled target within the top 10 but HNSW graph
traversal does not, whereas a shared dense-retrieval shortfall occurs when the target is missed even by exhaustive
search over the same vectors. The latter may arise from the embedding model, query formulation, document
construction, or the single-target relevance protocol, and is not attributed to any one of these factors. As expressed
in Equation (3), the total shortfall decomposes into these two components.
𝑆𝑡𝑜𝑡𝑎𝑙 = 𝑆𝑎𝑝𝑝𝑟𝑜𝑥 + Srepr
(3)
In Equation (3), S_total = 1 − H_HNSW, S_shared = 1 − H_exact, and S_approx = H_exact − H_HNSW, where
H_HNSW and H_exact denote the Hit@10 of HNSW and exact k-NN, respectively. Because the components are
computed from tier-level means, S_approx is a net quantity and can conceal individual queries for which HNSW
succeeded while exact k-NN failed. Exact k-NN servesas the exhaustive retrieval baseline by comparing each
query vector with all corpus vectors and returning the top 𝑘 = 10. Candidate vectors are materialised once per
corpus tier so that the measured phase captures only similarity computation and ranking, excluding repeated
storage and deserialisation overhead.
The exact baseline runs as AOT-compiled Dart, whereas ObjectBox HNSW executes as native C++ through
FFI, leaving a realistic implementation asymmetry that is acknowledged as a study limitation. For the lexical
baseline, BM25 indexes movie titles and overviews in SQLite FTS5, while TMDB identifiers remain unindexed.
Query terms are tokenised, individually quoted, and combined disjunctively before documents are ranked using
SQLite’s bm25() function, where more negative scores indicate higher relevance.
E. Data Collection Procedure
All three retrieval strategies were evaluated using a single shared timing harness to ensure identical
measurement conditions. For each query–strategy pair, the harness executed 10 unrecorded warm-up repetitions
followed by 50 timed repetitions using the same query input and 𝑘 = 10. Latency was measured with Dart’s
monotonic Stopwatch at microsecond resolution, while warm-up repetitions were used to reduce cold-start effects
such as ObjectBox page-cache initialization and initial FTS5 parsing. The 50 recorded samples were summarized
using the median and 95th percentile (p95), with the median selected as the primary measure because mobile
latency can be affected by scheduler activity and garbage collection. All raw latency observations were also
retained for subsequent inspection of distribution shape and outliers. Across five corpus tiers, 50 queries, and three
retrieval strategies, the procedure produced 750 measurement cells, corresponding to 37,500 timed retrievals and
7,500 warm-up executions. Retrieval rankings for accuracy evaluation were obtained through a separate untimed
call so that metric computation did not influence latency measurement.
The benchmark processed the five corpus tiers sequentially in ascending order. For each tier, the corpus was
loaded after the baseline memory checkpoint so that memory growth could be attributed to the corresponding
preparation stage, and results were stored before the next tier replaced the active data. At the end of each sweep,
three long-format datasets were exported: a per-cell summary containing median latency, p95 latency, Recall@10,
Hit@10, and reciprocal rank; a per-repetition raw latency dataset; and a per-checkpoint memory dataset. Each
record was labelled by corpus tier to support consistent aggregation and analysis. Reproducibility was maintained
through a deterministic experimental design: corpus tiers and evaluation queries were fixed, 𝑘remained constant
at 10, and no sampling or randomization was introduced during measurement. Consequently, repeated benchmark
runs executed the same workload under the same experimental configuration.
F. Measured Metrics
Query performance was evaluated using median and 95th-percentile latency calculated from 50 repetitions for
each query, strategy, and corpus tier. Retrieval fidelity was measured using Recall@10, defined as the proportion
of the exact k-NN top-10 results recovered by HNSW after deduplication and truncation to 𝑘. Exact k-NN has
Recall@10 = 1.0 by definition, whereas Recall@10 is not reported for BM25 because lexical retrieval does not
share the same vector-space ground truth.
Memory consumption was measured using process-level Proportional Set Size (PSS) obtained through
Android’s Debug.getMemoryInfo(), allowing native HNSW allocations to be captured. Separate benchmark
campaigns were used for latency, memory, and index-construction variability, with four PSS checkpoints recorded
per tier to attribute incremental memory to ObjectBox, exact k-NN preparation, and BM25 loading. Retrieval
relevance was evaluated using Hit@10 and Mean Reciprocal Rank (MRR) against the same human-assigned
target labels for all three strategies, enabling direct comparison between semantic and lexical retrieval.
G. Scope of Measurement and Analysis Technique
Measurement is confined to runtime retrieval. Index construction and corpus ingestion occur once during
dataset preparation, whereas query execution occurs on every user interaction and directly determines perceived

Suryanto & Mychael Maoeretz Engel
bit-Tech, 2026, 9 (2), 2271

responsiveness; the research question concerns which retrieval strategy a mobile developer should deploy for
interactive search, so offline preprocessing cost falls outside the measured scope. Index build time is accordingly
not reported, and this delimitation is restated among the study’s limitations.
Analysis is descriptive. Central tendency and dispersion; median, 95th percentile, minimum, maximum, and
standard deviation are reported per strategy per tier, and scaling behaviour is characterised by the ratio of latency
between the smallest and largest tiers. Recall@10, Hit@10, and MRR are reported as means across the 50 queries
together with their dispersion. No inferential hypothesis testing is performed, and no claim of statistical
significance is made; differences are reported as observed magnitudes together with the full latency distributions
from which they derive, so that the reader can assess separation directly.
IV. RESULTS
Latency measurements were obtained from a single application benchmark session covering 15 method–
corpus-tier conditions, with each condition comprising 50 queries and 50 timed repetitions per query, yielding
2,500 retrieval executions. These repeated measurements were used to characterize within-session runtime
variability and are not treated as independent experimental replicates or as an increased effective sample size.
Retrieval fidelity and known-target effectiveness were evaluated separately across three independent HNSW
index rebuilds for each corpus tier, yielding 150 query-level HNSW observations per tier; exact k-NN and BM25
were deterministic under the same corpus and query conditions. Memory measurements were obtained from three
repeated application runs per tier using four sequential process-level PSS checkpoints. Because these checkpoints
followed the loading sequence from baseline through ObjectBox/HNSW, exact k-NN preparation, and BM25, the
resulting increments are interpreted as process-level PSS changes under the specified loading sequence rather than
isolated algorithm-specific memory footprints.
A. Retrieval Latency
Table 2 presents the latency distributions of HNSW, exact k-NN, and BM25 across the five corpus sizes. HNSW
consistently produced the lowest median and p95 latency at every tier, with median latency increasing only from
0.108 ms at 100 records to 0.207 ms at 10,000 records. In comparison, exact k-NN increased from 0.163 to 22.400
ms, whereas BM25 increased from 17.198 to 47.350 ms over the same corpus range.
Tier
100
100
100
1k
1k
1k
3k
3k
3k
5k
5k
5k
10k
10k
10k

TABLE 2
RETRIEVAL LATENCY DISTRIBUTION BY METHOD AND CORPUS TIER (N = 2,500 TIMED SAMPLES PER CELL)
Method
Median (ms)
p95 (ms)
Mean (ms)
SD (ms)
Min (ms)
HNSW
0.108
0.158
0.115
0.055
0.079
Exact k0.163
0.193
0.167
0.072
0.128
NN
BM25
17.198
28.196
17.849
6.933
7.389
HNSW
0.158
0.198
0.165
0.053
0.114
Exact k1.861
1.998
1.892
0.214
1.573
NN
BM25
18.913
30.545
19.789
6.746
7.586
HNSW
0.183
0.238
0.190
0.062
0.135
Exact k6.149
6.747
6.203
0.215
5.038
NN
BM25
26.692
42.530
27.883
8.907
12.742
HNSW
0.192
0.244
0.200
0.057
0.151
Exact k10.661
11.359
10.768
0.398
9.159
NN
BM25
33.681
54.642
35.725
11.402
16.737
HNSW
0.207
0.278
0.216
0.057
0.147
Exact k22.400
23.266
22.511
0.611
18.298
NN
BM25
47.350
76.206
50.159
15.557
24.852

Max (ms)
1.102
2.627
196.735
1.359
10.064
40.188
1.647
9.490
53.533
1.717
20.952
68.440
1.068
25.623
179.738

Suryanto & Mychael Maoeretz Engel
bit-Tech, 2026, 9 (2), 2272

Fig. 2. Retrieval latency across corpus sizes for HNSW, exact k-NN, and BM25.

As shown in Figure 2, the latency advantage of HNSW became more pronounced as the corpus grew. At 100
records, HNSW and exact k-NN differed by only 0.055 ms, while at 10,000 records exact k-NN and BM25 were
approximately 108 and 229 times slower than HNSW, respectively. Across the tested range, HNSW median
latency increased only 1.31 times from 1,000 to 10,000 records and was well summarised by a logarithmic trend
(R² = 0.998), whereas exact k-NN increased 12.04 times with an approximately linear empirical cost of 2.291 µs
per record (R² = 1.000), and BM25 increased 2.50 times with a linear trend of 3.114 µs per record (R² = 0.992).
Because these fits rest on only five tier-level observations, they describe empirical trends within the tested range
and are not offered as asymptotic scaling laws.
Latency variability differed across methods, with p95-to-median ratios of 1.25–1.46 for HNSW, 1.04–1.18 for
exact k-NN, and 1.59–1.64 for BM25, indicating the largest relative tail latency for BM25. Exact k-NN became
proportionally more stable as corpus size increased, although isolated extreme observations remained across all
methods. As reported in Table 3, these latency differences were accompanied by increasing memory requirements,
with total PSS overhead rising from 5.82 MB at 100 records to 227.62 MB at 10,000 records.

Tier

100

TABLE 3
PROPORTIONAL SET SIZE AT EACH INSTRUMENTED CHECKPOINT BY CORPUS TIER (MEDIAN OF THREE APPLICATION RUNS)
Baseline
+ ObjectBox
+ Exact k-NN
+ BM25
Total overhead
Overhead
KB /
(MB)
(MB)
(MB)
(MB)
range
record
(MB)
179.88
181.80
182.13
184.17
5.82
3.09 – 6.12
59.56

1k

215.85

235.42

237.37

242.41

26.56

3k

237.82

290.53

305.70

319.59

82.16

5k

270.28

355.98

369.86

405.80

135.17

10k

361.41

524.00

579.32

590.81

227.62

25.79 –
29.83
79.91 –
82.19
133.96 –
135.52
227.01 –
246.07

27.20
28.04
27.68
23.31

The checkpoint measurements show that ObjectBox/HNSW accounted for the largest incremental memory
allocation at the larger corpus sizes. At 10,000 records, PSS increased from a 361.41 MB baseline to 524.00 MB
after ObjectBox loading, corresponding to an incremental footprint of approximately 162.59 MB; preparing exact
k-NN increased PSS further to 579.32 MB, and BM25 loading raised it to 590.81 MB. The final total overhead at
this tier was 227.62 MB, with an observed range of 227.01–246.07 MB across repeated application runs.
Memory consumption per indexed record became more stable once the corpus exceeded the smallest
experimental condition. The reported overhead corresponded to 27.20 KB per record at 1,000 records, 28.04 KB
at 3,000 records, 27.68 KB at 5,000 records, and 23.31 KB at 10,000 records, compared with 59.56 KB per record
in the independently constructed 100-record tier. Taken together with the latency results, these measurements
establish the empirical basis for comparing retrieval speed and resident-memory cost across the three on-device
strategies, while their practical implications are considered separately in the Discussion.

Suryanto & Mychael Maoeretz Engel
bit-Tech, 2026, 9 (2), 2273

B. Retrieval Fidelity of HNSW Relative to Brute-Force Ground Truth
Recall@10 measures the proportion of the exact nearest-neighbour set recovered and is defined only for the
vector-space methods; exact k-NN attains 1.000 by construction. Because HNSW graph construction is nondeterministic, the index was rebuilt three times per tier and the full evaluation repeated against each build. Across
these 15 evaluation runs (five tiers × three builds), exact k-NN and BM25 returned identical Hit@10 and MRR
values at every tier to six decimal places, confirming HNSW index construction as the sole non-deterministic
component of the pipeline.
As Figure 3 shows, Mean Recall@10 declined monotonically across all five tiers: 0.9320, 0.8924, 0.8485,
0.8393 and 0.8275, corresponding to 6.80%, 10.76%, 15.15%, 16.07% and 17.25% of true neighbours missed.
Build-to-build standard deviation fell between 0.0047 and 0.0093 at every tier, a coefficient of variation below
1.13% throughout, with no monotonic relationship to corpus size. The median per-query Recall@10 was 0.900 at
every corpus tier. Over the same range the standard deviation approximately doubled from 0.085 to 0.174, the
fifth percentile fell from 0.800 to 0.500, the minimum observation fell from 0.600 to 0.100, and the proportion of
queries scoring below 0.8 rose from 2.7% to 28.0%.
At the 10k tier, 11 of the 50 evaluation queries scored below 0.8 in all three independent builds and 10 queries
scored 1.000 in all three. The lowest-scoring queries were “Harry Potter and the Prisoner of Azkaban” (mean
0.267 across builds, range 0.100–0.500), “Batman Begins” (0.400 in all three builds), “The Cave of the Silken
Web” (0.533, range 0.500–0.600), “The Empire Strikes Back” (0.567, range 0.500–0.700) and “Lucy” (0.600 in
all three builds).

Fig. 3. HNSW Recall@10 relative to exact k-NN across corpus sizes.

C. Quality Gap Between Semantic and Lexical Retrieval
Table 4 summarizes Hit@10 and MRR for HNSW, exact k-NN, and BM25 across the five corpus tiers. HNSW
values are reported as means ± standard deviations across three independent index builds, whereas exact k-NN
and BM25 are deterministic. Both relevance metrics declined as corpus size increased, although the magnitude of
decline differed across retrieval strategies.
Tier
100
1k
3k
5k
10k

TABLE 4
HIT@10 AND MRR ACROSS RETRIEVAL METHODS AND CORPUS SIZES.
HNSW Hit@10
Exact k-NN
BM25
HNSW MRR
Exact k-NN
Hit@10
Hit@10
MRR
0.9733 ± 0.0115
0.9800
0.9600 0.9211 ± 0.0114
0.9267
0.8467 ± 0.0115
0.8800
0.9200 0.6095 ± 0.0107
0.6457
0.6667 ± 0.0306
0.7600
0.8200 0.4806 ± 0.0151
0.5391
0.6333 ± 0.0115
0.6800
0.7600 0.4770 ± 0.0113
0.5043
0.5533 ± 0.0115
0.6200
0.7400 0.4012 ± 0.0027
0.4263

BM25
MRR
0.9050
0.6827
0.6437
0.5884
0.5073

As illustrated in Figure 4, retrieval performance was comparable across methods at the 100-record tier, where
Hit@10 ranged from 0.9600 to 0.9800 and MRR from 0.9050 to 0.9267. From 1,000 records onward, however,
BM25 consistently achieved the highest Hit@10 and MRR, reaching 0.7400 and 0.5073, respectively, at 10,000
records. At the same tier, exact k-NN achieved a Hit@10 of 0.6200 and an MRR of 0.4263, while HNSW recorded
0.5533 ± 0.0115 and 0.4012 ± 0.0027.

Suryanto & Mychael Maoeretz Engel
bit-Tech, 2026, 9 (2), 2274

Fig. 4. Retrieval quality against corpus size: (a) Hit@10 rate; (b) MRR, with HNSW shown as mean ± SD.

The relative separation between lexical and semantic retrieval increased with corpus size. Compared with
HNSW, the BM25 Hit@10 difference changed from −1.3 percentage points at 100 records to +18.7 percentage
points at 10,000 records, while the corresponding MRR difference changed from −1.6 to +10.6 percentage points.
Relative to exact k-NN, BM25 shifted from a 2-percentage-point disadvantage in Hit@10 at 100 records to a 12percentage-point advantage at 10,000 records.
A distinction between retrieval fidelity and task relevance is also evident in these results. Exact k-NN achieved
Recall@10 = 1.000 by definition at every tier because it provides the exhaustive vector-space ground truth, yet
its Hit@10 declined to 0.6200 at 10,000 records. Table 5 therefore decomposes the HNSW Hit@10 shortfall from
unity into the component shared with exact k-NN and the additional component attributable specifically to
approximate HNSW retrieval.
Tier
100

TABLE 5
DECOMPOSITION OF THE HNSW HIT@10 SHORTFALL FROM UNITY
Total shortfall
Shared
with
Approximation
%
exact k-NN
component
shared
0.027
0.020
0.007
75.0

%
approx.
25.0

1k

0.153

0.120

0.033

78.3

21.7

3k

0.333

0.240

0.093

72.0

28.0

5k

0.367

0.320

0.047

87.3

12.7

10k

0.447

0.380

0.067

85.1

14.9

The decomposition shows that the shared component accounted for most of the HNSW shortfall at every corpus
tier, ranging from 72.0% to 87.3%. At 10,000 records, the total shortfall was 0.447, of which 0.380 (85.1%) was
shared with exact k-NN and 0.067 (14.9%) was attributable to HNSW approximation. Thus, only a minority of
the observed Hit@10 deficit at this tier arose from approximate neighbour retrieval itself.
The paired query-level comparison at 10,000 records further shows that BM25 and HNSW recovered partly
complementary sets of relevant documents. BM25 retrieved the labelled target within the top 10 for 14 queries in
which HNSW failed, whereas HNSW succeeded for four queries in which BM25 failed. Both methods retrieved
the target for 23 queries, while neither method succeeded for the remaining nine queries.
V. DISCUSSION
The results demonstrate that the three retrieval strategies occupy different positions across latency, memory,
approximation fidelity, and known-target retrieval effectiveness rather than forming a single performance
hierarchy. Across the primary nested series from 1,000 to 10,000 records, BM25 achieved the highest Hit@10
and MRR, reaching 0.7400 and 0.5073 at 10,000 records compared with 0.5533 and 0.4012 for HNSW (Table 4).
The independently constructed 100-record condition showed much smaller differences among the three methods,
but its relevance results should not be interpreted as part of the same scaling sequence because half of that corpus
consisted of evaluation targets. Meanwhile, HNSW consistently produced the lowest retrieval latency, whereas
exact k-NN provided the exhaustive vector-space reference by definition. These observations therefore support a
multi-objective interpretation: the preferred deployment configuration cannot be inferred from relative rankings

Suryanto & Mychael Maoeretz Engel
bit-Tech, 2026, 9 (2), 2275

alone but depends on the application's response-time budget, available memory, required fidelity to the densevector neighborhood, and definition of retrieval effectiveness.
The decomposition in Table 5 further clarifies why approximation fidelity and task-level effectiveness should
be treated separately. At the 10,000-record tier, 0.380 of the total 0.447 HNSW Hit@10 shortfall was also present
under exhaustive exact k-NN, whereas only an additional 0.067 was associated with HNSW approximation. Thus,
85.1% of the observed shortfall was shared with the exact dense-retrieval baseline, while 14.9% represented the
additional difference between approximate and exhaustive dense search. Because exact k-NN attained Recall@10
= 1.000 by construction yet retrieved the predetermined target within the top 10 for only 62% of queries, ANN
approximation alone cannot explain the task-level loss. However, this shared dense-retrieval shortfall cannot be
attributed uniquely to the embedding representation: query formulation, document construction, domain
mismatch, and the single-target relevance protocol may also contribute. The principal methodological implication
is therefore that high fidelity to a vector space does not necessarily imply high effectiveness for the downstream
known-target task.
The stronger observed BM25 performance at the larger tiers may reflect differences in how sparse and dense
representations preserve discriminative information, but the present experiment does not directly establish the
underlying mechanism. One plausible interpretation is that terms with high lexical specificity remain useful for
identifying a predetermined movie, whereas the general-purpose all-MiniLM-L6-v2 representation may place
semantically similar plots close together. Confirming such an explanation would require additional analyses of
query–target lexical overlap, inverse-document-frequency profiles, target-to-distractor cosine margins,
embedding-space density, or alternative encoders. The present findings are nevertheless consistent with previous
evidence that dense representations do not uniformly outperform term-weighting approaches [24], and with
reports of sparse–dense complementarity [22]. This complementarity is also visible at 10,000 records: BM25
retrieved the labelled target for 14 queries that HNSW missed, HNSW succeeded for four queries that BM25
missed, both methods succeeded for 23 queries, and neither succeeded for nine. These paired outcomes suggest
that the two representations capture partly different retrieval signals and provide a stronger motivation for future
hybrid evaluation than a simple claim that either sparse or dense retrieval is universally superior.
The decline in mean HNSW Recall@10 from 0.9320 to 0.8275 should likewise be interpreted cautiously.
Although the median per-query Recall@10 remained 0.900 at every tier, the fifth percentile declined from 0.800
to 0.500 and the proportion of queries below 0.8 increased from 2.7% to 28.0%, indicating that the deterioration
was concentrated among a subset of queries rather than representing a uniform shift. Several of the lowest-scoring
cases involved franchise films, including Harry Potter and the Prisoner of Azkaban and Batman Begins, for which
closely related documents may create difficult local neighborhoods. Graph-based ANN studies have shown that
retrieval behavior depends on graph structure and search configuration [13]. However, because no embeddingdensity analysis or HNSW parameter ablation was performed here, the observed failures cannot be conclusively
attributed to dense franchise clusters or premature graph traversal. In particular, the fixed/default HNSW
configuration across changing corpus sizes means that the observed Recall@10 decline should be regarded as
behavior of the tested configuration rather than an inherent scaling property of HNSW.
Latency and memory results complete this multi-objective picture but also require interpretation within their
measurement boundaries. HNSW median latency increased only from 0.158 ms at 1,000 records to 0.207 ms at
10,000 records and was well described by a logarithmic trend over the tested range, whereas exact k-NN showed
an approximately linear empirical trend and reached 22.400 ms at 10,000 records (Table 2). Although exact k-NN
was approximately 108 times slower than HNSW at that tier, an absolute retrieval latency of 22.4 ms may still be
acceptable for some interactive applications, particularly because query encoding, serialization, rendering, and
other end-to-end costs were outside the measurement boundary. Memory results should be interpreted with similar
caution: the sequential PSS procedure increased from baseline through ObjectBox/HNSW, exact k-NN
preparation, and BM25 loading, so the increments reported in Table 3 represent PSS changes under the specified
loading sequence rather than isolated algorithmic footprints. Nevertheless, the measurements reinforce the
importance of treating memory and index footprint as first-class deployment metrics alongside latency [25],
consistent with prior evidence that resource constraints can alter storage–latency trade-offs between retrieval
systems [18]. Overall, the results are better understood as a deployment-specific Pareto landscape than as evidence
that one method is universally superior; independent-session latency measurements, isolated per-strategy memory
profiling, parameter sweeps, energy and thermal measurements, and end-to-end query-encoding costs remain
necessary to determine how broadly these trade-offs generalize.
VI. CONCLUSIONS
This study shows that on-device retrieval-strategy selection should be treated as a multi-objective engineering
problem involving latency, memory consumption, approximation fidelity, and known-target retrieval
effectiveness rather than as a simple comparison between approximate and exact search. Under the evaluated
configuration—a Samsung Galaxy A73 5G, a TMDB movie corpus, 384-dimensional all-MiniLM-L6-v2
embeddings, corpus sizes up to 10,000 records, and the tested HNSW configuration—HNSW consistently

Suryanto & Mychael Maoeretz Engel
bit-Tech, 2026, 9 (2), 2276

produced the lowest retrieval latency, while BM25 achieved the highest Hit@10 and MRR across the primary
nested series from 1,000 to 10,000 records. At 10,000 records, BM25 reached a Hit@10 of 0.7400 and an MRR
of 0.5073, compared with 0.5533 and 0.4012 for HNSW, whereas HNSW achieved a median latency of 0.207 ms
and a mean Recall@10 of 0.8275. Exact k-NN showed an approximately linear empirical latency trend and
reached 22.400 ms at 10,000 records; although substantially slower than HNSW in relative terms, this absolute
latency may remain operationally acceptable for applications with appropriate response-time budgets. Similarly,
the observed PSS increments should be interpreted within the study’s sequential loading procedure rather than as
isolated algorithmic memory footprints. The findings therefore do not establish a universally superior retrieval
method; instead, they characterize a deployment-specific trade-off in which the appropriate strategy depends on
corpus scale, latency and memory budgets, retrieval objective, and the relevance definition used by the application.
Beyond the direct systems comparison, the principal methodological contribution is the explicit separation of
approximation fidelity from known-target retrieval effectiveness. At the 10,000-record tier, 85.1% of the HNSW
Hit@10 shortfall was also observed under exhaustive exact k-NN, while only 14.9% represented the additional
shortfall associated with approximate retrieval. This demonstrates that ANN approximation alone cannot explain
the observed task-level loss and that high fidelity to an embedding-space neighborhood does not necessarily imply
successful retrieval of a predetermined target. The shared dense-retrieval shortfall may reflect several factors—
including query formulation, document construction, embedding-domain suitability, and the single-target
evaluation protocol—and should therefore not be attributed solely to the embedding representation without
additional ablation experiments. These conclusions are bounded by the use of a single Android device, one movie
domain, 50 manually constructed queries, a single known target per query, one general-purpose embedding model,
a fixed HNSW configuration, native-C++ versus AOT-Dart implementation asymmetry, retained corpus
duplicates, sequential PSS measurement, only three independent HNSW rebuilds, and the absence of independent
latency sessions, query-encoding time, energy consumption, and sustained thermal measurements. Future work
should therefore prioritize multi-device and independent-session replication, validated and more diverse query
sets, isolated per-strategy memory profiling, systematic HNSW parameter sweeps, alternative or domain-adapted
embeddings, and end-to-end energy and thermal evaluation before assessing more complex hybrid sparse–dense
retrieval architectures.
FUNDING INFORMATION
This study was conducted without external financial support.
CONFLICTS OF INTEREST
Authors state no conflict of interest.
DATA AVAILABILITY STATEMENT
The data that support the findings of this study are available from themoviedb.org. Restrictions apply to the
availability of these data, which were used under license for this study. Data are available
https://developer.themoviedb.org/docs/getting-started with the permission of themoviedb.org. Derived data
supporting the findings of this study including consolidated latency, Recall@10, Hit@10, MRR, and PSS memory
measurements are available within the article and from the corresponding author, S., upon reasonable request.
AUTHOR CONTRIBUTION STATEMENT
1

Suryanto : Conceptualization, Methodology, Software, Validation, Formal analysis, Investigation, Data
curation, Writing - original draft, Visualization. Mychael Maoeretz Engel2: Conceptualization, Methodology,
Supervision, Writing review & editing, Project administration.
