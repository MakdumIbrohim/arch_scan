# Source: s11265-026-02011-x.pdf

Journal of Signal Processing Systems
(2026) 98:40
https://doi.org/10.1007/s11265-026-02011-x

RESEARCH

Safety and Security Critical Systems with Rust
Malte Munch1 · Marcus Lindner2 · Johan Eriksson3 · Pawel Dzialo1 · Per Lindgren1
Received: 19 March 2026 / Revised: 31 July 2026 / Accepted: 12 August 2026
© The Author(s) 2026, modified publication 2026

Abstract
Rust is a modern systems level language with built in safety features providing strong guarantees to memory safety and
defined behavior. In this work we identify challenges and opportunities for adopting Rust in the context of safety-critical
systems. In particular we focus on software safety and security requirements akin to ISO 26262, IEC 61508, and ISO/
SAE 21434. We discuss Rust based development in relation to commonplace C/C++ software design and validation processes. Furthermore we compare two distinct system categories: hosted and bare-metal systems and which opportunities
and challenges developers face in the context of safety and security certification in each of them.
Keywords ISO 26262 · Software certification · Software security · Cybersecurity · Security certification · Rust ·
MISRA C · Memory safety · DO-178C · ISO/SAE 21434 · Linux · libc · AUTOSAR · Coding guidelines

1 Introduction
Ensuring the functional safety of safety-critical systems,
requires rigorous development processes. The increased
connectivity of safety-critical systems, inevitably brings
cybersecurity concerns into attention. Confidentiality, integrity, and availability of information is no longer confined,
but extends beyond the physical perimeters of the system. It
can be argued that traditional development processes based
on C/C++ language subsets and guidelines no longer suffice
due to their unsafety. In traditional development processes

Malte Munch
malte.munch@ltu.se
Marcus Lindner
marcus.lindner@scania.se
Johan Eriksson
johan.eriksson@grepit.se
Pawel Dzialo
pawel.dzialo@ltu.se
Per Lindgren
per.lindgren@ltu.se
1

Department of Computer Science, Electrical and
Space Engineering, Luleå University of Technology,
Laboratorievägen 14, Luleå 97187, Norrbotten, Sweden

2

Scania AB, Luleå, Sweden

3

Grepit AB, Luleå, Sweden

the usage of C/C++ and its confinement to subsets through
guidelines is common and encouraged [1]. This seems to
be insufficient as memory-related weaknesses, classes of
vulnerabilities that can be completely evaded by the usage
of a memory-safe programming language, still rank high
(Out-of-bounds Write (2nd), Out-of-bounds Read (6th), Use
After Free (8th)) in the 2024 CWE Top 25 Most Dangerous
Software Weaknesses [2].1
In 2024, the Biden White House Administration stressed
the need to act and mentioned the Rust language as a promising alternative [4].
In 2025, an independent group of 21 authors from academia and industry also demanded action. They describe
the presence of memory related vulnerabilities as endemic,
underpinning the analysis that this state is not going to
change unless a systemic shift happens [5].
The european union is responding as well; by releasing
legislation targeting digital connected devices in the cyber
resilience act (CRA) [6] and critical infrastructure in the
NIS 2 Directive [7]. Though not specifically focusing on
the intersection of safety and security critical systems these
developments show the emerging awareness for the need to
act across the broad spectrum of cybersecurity.
These developments are increasingly reflected in the
industry with major car manufacturers starting consortia
1

The 2025 Edition does not look much different: Out-of-bounds
Write (5th), Out-of-bounds Read (8th), Use After Free (7th) [3].

40

Page 2 of 12

and reporting first adoptions of Rust in automotive development [8, 9].
Introductions to Rust, also in the safety-critical and
embedded domain have previously been given in [10–12]. In
this paper, we identify a set of key challenges and opportunities to Rust based development of safety and security critical
systems. We focus on safety and security requirements akin
to ISO 26262 and IEC 61508 as well as ISO 21434 in the
context of two distinct environments: hosted systems (e.g.
Linux, but also AUTOSAR AP/QNX/VxWorks) and baremetal solutions (AUTOSAR CP/RTIC). We use dynamic
application loading and heap-allocations as the distinguishing factors between hosted and bare-metal solutions. Where
bare-metal environments feature neither dynamic application loading nor heap allocations via a standard library. That
means all code (operating system and application logic) is
linked together in one step whereas in a hosted environment
the hosting kernel is compiled and linked independent from
the applications that it will execute during runtime.
The paper is outlined as follows: Section 2, covers safety
and security standards, the underlying problem with permissible undefined behavior, attempted mitigations for C/C++
(MISRA guidelines), and Rust (at language level). Section
3 identifies a set of key challenges and opportunities using
Rust in safety-critical systems in comparison to C/C++ for
both bare metal systems (Section 3.1) and hosted systems
(Section 3.2). Section 4 is dedicated to the common observation of increase in codesize over time [13] and if and how
this affects Rust. In Section 5, we assess three commercially
available qualified-to-standards Rust toolchains along with
recent industry developments regarding standardization of
safety practices and coding guidelines for Rust.2 In Section
6 we elaborate on the identified opportunities, and propose
hardening of the Rust semantics to further improve reliability and deducible properties of Rust applications.

2 Background
2.1 Safety and Security Standards
Common standards used in the development of safety-critical systems are the ISO 26262 series [1] (automotive) and
IEC 61508 [14] (industrial). IEC 61508 originates as early
as 1998 whereas ISO 26262 was first introduced in 2011 as a
refinement of IEC 61508 for the road vehicle realm. Both are
standards that define functional safety for equipment applicable throughout the lifecycle of safety-related systems. For
other domains we find similar standards, e.g, DO-178C [15]
for aviation and IEC 62304 for medical equipment [16].
2

This paper is not based on the latest edition of standards and current
Rust documentation by SAE.

13

Journal of Signal Processing Systems

(2026) 98:40

While the mentioned standards are typically not mandated,
they have gained wide adoption towards product certification3 in respective domains and serve to establish comparable levels of safety along the supply chain.
The ISO/SAE 21434 standard has been recently introduced (2021), defining engineering requirements for
cybersecurity risk management in the context of road vehicles[17]. A unique aspect of this standard is that it in practice
is required for type approval through UNECE Regulation
155 [18]. ISO/SAE 21434 and UNECE R155 are turning
points in standards and type approval as continuous updates
might become part of type approval which traditionally
has been a once-only process. This is a novelty in safety
and security standardization and the only correct way to
address security, which has to take a dynamic, hostile environment into account (whereas with safety you can make
static assumptions).4 Consequently, this shift in standardization will require new technical and organizational responses
to adhere to the defined requirements. It will reshape the
development process of safety (and then security) critical
systems from develop once towards evolve continuously.
The necessity for a system that carries out these continuous updates is already accounted for in UNECE R156 which
describes the requirements for type approval of a System
Update Management System (SUMS) [19].

2.2 Undefined Behavior may Cause Demons to Fly
out of your Nose
Languages like C/C++ have been developed with performance in mind, for which code generation guarantees
assume programs for which the behavior is defined. This
assumption allows the compiler to use undefined behavior
for code optimization, producing highly efficient binaries.
The downside is that the generated code exposes arbitrary behavior (including demons flying out of your nose)
along any path leading up to undefined behavior. This was
observed already in a Usenet:comp.std.c discussion
in 1992 [20].
The C/C++ languages have undergone multiple revisions
since 1992. In recent editions C++ started to add memory
safety features (lifetime checks) similar to the ones of Rust
described in Section 2.5. These are however additions,

3

With product we talk about intermediate products such as an operating system, a library, a computing chip, RAM, complete devices,
everything except an end product (brought to market by an original
equipment manufacturer (OEM), which is subject of type approval,
where legislative requirements count

4

The only other feasible alternative would be to statically standardize attacks and attackers too, which is not capturing the real world
scenario sufficiently; a non-exhaustive list of scenarios that have to be
taken into account is defined in Annex 5 of UNECE R155

Journal of Signal Processing Systems

(2026) 98:40

requiring toolchain switches, adoption and cleanup of legacy code.
The underlying problem of permissible undefined behavior still remains to this date. Memory unsafety (e.g., out
of bounds array indexing, use-after free, double free, etc.)
are prominent and still highly prevalent examples, as mentioned in Section 1.

2.3 MISRA C/C++
The shortcomings and problems that come with the usage
of the C/C++ programming languages are known and
acknowledged in the safety critical software domain. Yet
those are (still) the most commonly used languages in the
safety critical and embedded field [21].
MISRA C aims to reduce the risks that come with the
usage of the C programming language by providing guidelines that try to mitigate common sources of error or confusion. The first published version of MISRA C stems from
April 1998, with the latest version being released in 2025
[21]. The guidelines consist of 22 Directives and 201 Rules.
The Directives are more coarse and targeted at the overarching project scope, e.g., that all software must have corresponding documentation stating its necessity (Directive 3.1
[21]). The Rules on the other hand describe more tangible
guidelines such that easily confusable characters such as ’1’
and ’l’ are not allowed to be the distinguishing characters
between variables.
Guidelines come with different strictness levels that
define to which extent they have to be applied. The strictness
levels are Mandatory, Required5, Advisory6, or Disapplied.
Over 90% of the guidelines fall into either the Required or
Advisory case. Mandatory guidelines are compulsory, while
it is allowed to violate Required guidelines if the violation is
documented and appropriately justified. Advisory guidelines
should be followed, a deviation does not need to be justified.
Disapplied guidelines do not apply at all.
MISRA C is suited for advising developers directly as
well as for developing tools that can automatically check
whether code adheres to the MISRA Rules.7 MISRA C++,
similarly provides guidelines for the use of C++ in safetycritical applications. MISRA C++ was first launched in
2008, its latest revision has been released in 2023.
In its 2025 edition MISRA also released an Addendum
6 ranking the applicability of the guidelines when using
the Rust programming language, classified by the usage of
unsafe. The Addendum mentions that for the Directives a
majority also applies to Rust whereas in the Rules almost
5

Guidelines are formulated with "shall"

6

Guidelines are formulated with "should"

7

Guidelines are either decidable or undecidable, in the latter case a
compliance can not be deduced programmatically.

Page 3 of 12

40

half of them (95 out of 201) do not or only partially apply
when using unsafe Rust. For safe Rust only (62 of 201)
Rules apply fully or partially [22]. Reasons for Rules to not
apply are for example different syntax: Octal notation initiated by a leading zero 0 in C can cause confusion, thus
it is discouraged by MISRA C (in Rust it is 0o). Another
reason is more sound language design: A match clause in
Rust requires the conjunction of match arms to cover the
complete range of the type, thus eliminating the necessity of
all MISRA Rules concerned with well-formed switch statements. A reason for Rules to continue to apply for Rust is
for example the danger of a stack overflow, which we will
discuss in Section 6.3.

2.4 Rust
Rust is a modern systems level programming language seeking to address many/most of the issues of C/C++ brought
to attention by MISRA. To do so, Rust’s uses a fundamentally different approach to memory management, and a clear
separation between safe and unsafe code. Further, it offers
zero-runtime-cost abstractions.

2.5 Memory Management
Safe Rust guarantees that each memory allocation has
exactly one defined owner. From the begin (allocation),
throughout the lifetime, all the way to the automatic deallocation at the end. References are possible, either an infinite
amount of read-only references or at most one that can also
alter an allocation. These strict and simple rules, that are
enforced by the compiler (even in multi-threaded contexts),
prevent race conditions. This source of undefined behavior
is completely eliminated in safe Rust.
2.5.1 Dynamic Heap Allocations
With ergonomics in mind, the std library of Rust makes
the assumption that allocations are infallible. However, in
reality, memory is a finite resource, thus the underlying allocator may internally run Out Of Memory (OOM), with the
only option to call into panic!, which is defined behavior
but may have catastrophic consequences for the reliability
of the running application. In Section 6.1 we will discuss
possible mitigations.
In case a reference to a resource becomes unreachable
(e.g., a variable t goes out of scope), Rust automatically
injects code calling t.drop(). This is a unique improvement of Rust compared to other memory-safe languages
which use an unpredictable (from the application perspective) garbage collection process. In case of dynamic data
structures the drop implementation will de-allocate (and

13

40

Page 4 of 12

Journal of Signal Processing Systems

(2026) 98:40

re-cycle) the memory. However, Rust’s std library assumes
the underlying allocator to be incapable of de-allocating
cyclic data structures, with the consequence that Rust may/
will leak memory (even in the case of purely safe code).
Based on that assumption, the programmer may from safe
code even instruct the compiler to voluntarily leak memory
Box::leak(x). The thinkable attack scenario is that
an (external) malicious actor triggers code that allocates
and leaks repeatedly until system resources are exhausted
(OOM). Arguably, the design decision is a missed opportunity regarding the reliability of Rust, which we return to in
Section 6.2.
As mentioned above this describes behavior of the std
library. In Rust it is easily possible to develop applications
using no_std, turning off all dependencies on surrounding
libraries and external allocators, making it trivial to fulfill
the requirements for a bare metal system.

Dereferencing of raw pointers, calls of unsafe functions,
reading or writing mutable static variables, implementation
of unsafe traits, and accessing fields of unions.
These actions can be used in cases where defined behavior can/should not be established by the Rust language and
compiler, for example:

2.5.2 Stack Allocations

The pivotal point, is that a developer has to explicitly optout of the strong guarantees that Rust provides. Defined
behavior is the default, nothing that needs to be activated
or added through features, compiler additions, or third party
tooling.

Rust assumes stack space allocations to be infallible. However, any occurrence of stack overflow leads to UB, invalidating the integrity of the whole system. Hardware assisted
Memory Protection may be used to prevent the system from
running into UB, but will not solve the reliability issue
in context of critical applications. In Section 6.3, we will
return to the problem.

2.6 Runtime Checks
For cases out of reach by static analysis, the Rust compiler
injects runtime checks (asserting the safety condition for
e.g., memory safety, bounds checking, division, etc.) in the
generated binary. In case safety conditions are violated at
run-time, the generated code calls panic! to terminate
execution in a defined way. In this way, the code execution
of safe Rust is guaranteed to almost never reach UB, thus
a leap-step improvement over C/C++. The obligation of
defined behavior lies with the Rust language and Rust compiler infrastructure, not with the developer, best practices or
third party tooling.

2.7 Unsafe Rust
In contrast to C/C++, Undefined Behavior (UB) is only permissible for sections of code explicitly marked unsafe,
while for safe Rust, the compiler ensures defined behavior.
This opt-out of the strict safety obligations of safe Rust
allows five additional actions, also called unsafe superpowers [23]:

13

1. Interfacing the environment: e.g., calling into assembly,
C/C++ (SP2), interacting with an underlying operating
system (SP1/SP2), and/or accessing the underlying hardware through memory mapped peripherals (SP1).
2. Interfacing other, marked-as-unsafe, items: e.g., calling
unsafe Rust-functions(SP2), and implementing unsafe
traits (SP4).
3. Optionally, unsafe can be used to address limitations
of the current Rust compiler: e.g., copy free splitting of
arrays into non-overlapping slices (SP1).

2.8 Safe Zero-Runtime-Cost Abstractions
Being a systems level programming language, Rust shares
domain specific requirements with C/C++, e.g., offering
low-level control and producing efficient, target-specific
executables.
This is achieved by building upon the existing optimizing
backend compiler infrastructure, by the LLVM project for
the code generation.
Rust together with the optimizing LLVM backend provides zero-runtime-cost abstractions. This implies, that no
execution overhead is to be expected besides the bare minimum to uphold safety invariants.8 As an example, raw array
indexing typically implies run-time overhead (as memory
safety is validated at run-time), while iterator access can be
proven safe at compile time. Thus, where applicable, using
Rust abstractions, performance of the generated binary will
be on par with an unsafe C counterpart, and indeed outperform any C implementation that enforces safety at run-time.
Zero-runtime-cost abstractions can be used to provide
safe Application Programming Interfaces (APIs) to code
that internally uses unsafe code and thus bridging the safe
and unsafe worlds in a controlled manner. Contracts for safe
use can be enforced by the Rust type system, where attempts
8

In general zero-runtime-cost abstractions imply that high-level
constructs (classes, wrapper functions, iterators, type templates,
etc) will not incur any runtime overhead compared to its low-level
implementation.

Journal of Signal Processing Systems

(2026) 98:40

- involuntary (bugs), and voluntary (attacks) - of misuse are
rejected at compile time. A prominent example thereof is
the Rust standard library, which internally uses unsafe code,
to bind to a libc implementation, for interacting with an
underlying operating system while providing safe APIs for
operating system services (I/O, memory allocation etc.).
Other examples include a plethora of publicly available crates (Rust libraries) providing safe APIs (bindings)
to unsafe legacy C/C++ libraries. Together these provide a
migration path towards Rust based development in almost
all domains (web, sound/graphics, compute, AI etc.). It is
even more encouraging from safety and security perspectives to see the increasing number of native Rust crates to
consistently reduce the need for dependencies to unsafe
legacy code.

2.9 Undefined Behavior in Rust
To summarize, the goal of safe Rust, is to ensure defined
behavior of the executing binary at all times.9 Exceptions to
guaranteed defined behavior are:
1. Unsafe code: The goal is to isolate code that needs to
opt-out of the strict compiler checking into code small
blocks that particularly scrutinized
2. Stack overflow: leads to undefined behavior, thus in that
perspective outside of the (current) Rust guarantees.
3. Bugs/shortcomings in the Rust toolchain: A historic and
now fixed example thereof were infinite loop constructs
without side effects being UB [24].

3 Challenges and Opportunities
Safety critical systems may vary largely in their topology and required Safety Integrity Level (SIL), moreover,
their overall safety is context dependent [25]. Historically,
safety and security could be treated in separation. Academic
research evolved into disparate disciplines with limited
overlap. With increased connectivity, a shift of paradigm is
required to cover the overlap between safety and security.
As an example, Security Engineering author Ross Anderson
started to teach security and safety in one course whereas
they have been two separate ones before [26]. The safety/
security overlap gives rise to new challenges. In contrast
to the safety domain where a system must be fault tolerant
to sustain in hazardous conditions, systems in the security
domain have to be defended against dynamic threats. In the
9

In conjunction with the assumption that executing hardware is
behaving according to specification, which is not always the case, but
an area that is payed dedicated attention to in safety standards (e.g.
ISO 26262-11:2018).

Page 5 of 12

40

former scenario the challenge lies in addressing bad luck
with more or less static probability of hazards, in the latter
responses to an attacker that actively tries to turn the odds
against the system have to be found.
In the following, we discuss challenges and opportunities
for two classes of critical systems: bare metal systems, and
hosted systems.

3.1 Bare-Metal Systems
In this category we find systems supported by linkedtogether, library-based (Real-Time) Operating Systems. For
the automotive domain, operating systems standards have
evolved (e.g., AUTOSAR CP) and are widely adopted. The
AUTOSAR initiative was formed in 2003 by key European automotive actors (BMW, Bosch, Continental, Mercedes-Benz, Siemens, and Volkswagen). Over the last two
decades, AUTOSAR has grown to include US and Japanese
actors as core members, and gained world wide uptake [27].
In the industrial automation and avionics domains we see
similar constellations, where qualified to standards operating systems along with supporting infrastructure are widely
adopted.
These standards are implemented by vendors who sell
their respective implementations (e.g. EB tresos OS [28],
MICROSAR Classic [29]). These typically provide safety
manuals or guidelines which, when followed, uphold
the criteria for safe/secure usage within the qualification
domain. While legislations (e.g., Automotive type approval)
typically do not stipulate specifics (methods, tools and processes), vendors can build upon pre-qualified implementations and processes when arguing safety and security of
their products.
Besides the aforementioned, functional correctness
of the code needs to be argued, depending on the safetycriticality of the component in question. In cases where a
formal specification exists, one may adopt different formal
verification techniques, where deductive verification using
e.g., Frama-c [30] for programs written in C, and Creusot
[31] for programs written in the Rust can be done. If formal
specifications might be lacking, deemed too complex, or are
not required, lighter weight alternatives such as (coverageguided) fuzz-based testing [32], down to manual unit and
integration based testing [33] can be used.
Non-functional requirements typically include real-time
properties and resource constraints (memory, power-consumption etc). Hard real-time guarantees require schedulability analysis based on worst-case execution time analysis,
which is a large topic on its own. Mechanisms for scheduling, resource allocation etc. are highly dependent on the
underlying infrastructure, and thus left out of the discussion.

13

40

Page 6 of 12

3.1.1 Challenges of Traditional C Based Methods
As discussed in Section 2 traditional software development
in C/C++ implies a high risk of breaking safety and security
invariants. Following the MISRA C guidelines, mitigates
inherent risks caused by the underlying problem of permissible UB only partially. This is apparent as MISRA C Rule
1.3 classifies general UB as undecidable, and claims only to
address a certain set of common/often occurring scenarios
specifically whereas the rest of the UB is non-compliant
too by catch-all Rule 1.3 [21]. The problem with C/C++
increases with complexity and code size, as each and every
line of code may invalidate the requirements for safe/secure
use of the underlying infrastructure, essentially weakening
pre-qualification guarantees.10

Journal of Signal Processing Systems

(2026) 98:40

allows the semantic gap between specification and code to
be narrowed.
Low level hardware interactions can especially benefit
from Rust guarantees, for example type state programming
can be used to enforce mutual access restrictions for hardware, such as pin access on microcontrollers. These restrictions are from that point on enforced by the compiler and
eliminate misuse.

3.2 Hosted Systems
As a hosted system we define one that has dynamic application loading as well as dynamic memory allocation (see
Section 1). Thus, we have two domains of development:
userland and kernel.

3.1.2 Challenges for Rust Based Approaches

3.2.1 Challenges of Traditional Methods

Operating systems, interfaces, drivers and standards have
evolved over decades and have as such a strong safety
argument as being proven in use. Rust in contrast has to be
adapted into such a grown ecosystem. In [10] the authors
give an example for a transitional approach using foreign
function interfaces (FFI) to bind Rust and C code together.
Pre-qualification requirements of hardware and software
components may assume C/C++. Using Rust, the developer
would need to argue that a Rust equivalent, upholds the
same or stronger guarantees.
Sourcing competent developers might be a problem (not
exclusive to Rust, Ada faces the same challenge [34]). However, using languages such as Ada and Rust, the obligation
for correctness is shifted towards the tool, reducing risk at
the cost of a higher initial investment. Google reported success in retraining staff in Rust. They created their own, publicly available [35], Rust training material and conducted a
survey with training participants: 2/3 of them felt confident
to contribute Rust code after 2 months or less of usage [36].

In context of hosted systems, its the obligation of the developer to uphold the contract for safe interaction. Each line of
C/C++ may violate this contract. This topic has long been
known and calls to action are getting louder [4, 5]. In effect,
no matter how safe and secure the services provided by
the host are, safety and security of the system is up to the
developer.

3.1.3 Opportunities for Rust Based Approaches
An obvious benefit is the guarantees that Rust brings over
C/C++: A project, even written completely in unsafe Rust,
satisfies 91 MISRA Rules by default (becoming 139 when
using safe Rust only). Automated tools can traverse dependencies to aid the developer, e.g., finding known vulnerabilities and use of unsafe code. Rust brings the opportunity
for better systems engineering as the high level language
10

An increased codesize raises the probability for bugs in Rust too.
The advantage when using Rust is the split into safe and unsafe code.
Under the assumption that the minority of code is crucial unsafe code.
These specifically marked unsafe blocks can then be vetted more
thoroughly

13

3.2.2 Challenges for Rust Based Approaches
In contrast to the use of traditional C/C++, the contract
between the user application and host can be validated at
compile time, providing an outset for arguing safety and
security at system level. As an example, the Rust std library
provides safe abstractions of operating system services.
The usage of dynamic memory allocation is common in
non-critical environments. For critical systems, the challenge lies in allowing dynamic memory allocation while
keeping predictability. In hosted environments (e.g., Linux)
we usually have three layers involved in dynamic memory
allocation:
1. The Rust Layer, defining String, Box, Vec, and its
challenges will be discussed in Section 6.1 and Section
6.2. This layer is less problematic as the code is compiled
by the Rust toolchain, thus gaining all performance and
safety benefits that Rust brings.
2. The libc Layer, defining C-APIs like malloc and
free. This is the more problematic layer. It has been
chosen because it is already available on hosted platforms. However only few of the functions are used regularly, with malloc() and free() being the most used
ones. It is inherently unsafe as it is written in C (recall
Section 1). It is not passed through the Rust toolchain

Journal of Signal Processing Systems

(2026) 98:40

but just linked (whether statically or dynamically does
not matter). The libc layer is also missing out on the
opportunity to benefit from LLVM optimizations while
keeping defined behavior.
3. The Linux Kernel, defining APIs such as mmap. This
layer is non-debatable once one chooses to use Linux (or
another kernel) as operating system. With the advent of
the Rust programming language in the Linux kernel it is
possible that this layer will, over time, benefit from Rust
safety gains as well.11
With the upper and lower layer being pretty much fixed,
one challenge lies in thinning the complexity in the middlelayer. A re-implementation in Rust of libc is tried in [38].
We discuss an approach focusing only on memory allocation in Section 6.1.1.
3.2.3 Opportunities for Rust Based Approaches
Rust delivers a major improvement over C based development, by providing modern tooling, including a native build
system, linters, test environment, library management and
code documentation. Given its low runtime requirements
Rust can be used everywhere where C is used today in userland (Linux, QNX, VxWorks,...). Safety and security critical
systems will benefit from the guarantees safe Rust provides,
making Rust a good choice when facing requirements like
ISO/SAE 21434.

4 Safety, Security, and Program Evolution
Traditional safety critical systems address more or less
static hazards and apply established mechanisms to mitigate
risks. These hazard probabilities are (assumed to be) static
throughout the lifecycle of a product and can thus be specified statically. Safety critical systems which are connected
to the larger outside world through a plethora of interfaces
increase their attack surface targeted by potential malicious
actors. The entities of concern to be modeled are in addition
to the static hazards constantly changing threats.

4.1 S-Type and E-Type Programs
In his article "Programs, Life Cycles, and Laws of Software
Evolution" Meir M. Lehman introduces two categories of
programs: The S-type and the E-type [39].
The former being characterized by the existence of a
strict problem specification to which the S-type program is

Page 7 of 12

40

an implementation of a solution.12 These programs can be
proven correct as adhering to their specification. Examples
of these programs are implementations for classical computer science problems such as approximation of π , determination of a greatest common denominator, or the traveling
salesman problem.
In contrast, the E-type13 program is capturing a much
larger context both throughout program development
(changing requirements, changes to the problem statement), runtime (deviation from expected runtime context),
and lifetime(changing demands/wishes by customers/the
society).
Traditional safety critical systems as well as the safety
and security critical systems of the future are clearly E-type
programs. We can see the interconnectedness of the new
security critical systems further exacerbate the dynamicity
of requirements and making them even more E-ish compared to traditional safety critical systems.
With this insight comes the applicability of The Laws of
Program Evolution [39]. Among these is the Law of Increasing complexity: that a program, if it changes (E-type),
through its lifetime will become more complex unless sufficient countermeasures are undertaken. This is a serious and
demanding safety and security issue, if we recall that "The
worst enemy of security is complexity" [40]. Safety standards argue along the same line calling for simplicity and
reduced complexity (even naming indicators of complexity
in ISO 26262-6:2018 7.4.3).

4.2 Growth Risks
Rust clearly brings leapstep improvements regarding
maintainability, security, and quality of code for safety
and security critical software to the table. The challenge
that lies ahead here is to not mistake these improvements
to be immune to complexity and growth. Google, namely
the Android project, pivots to Rust with great success: tremendous security and productivity gains have been reported
recently [41].
Without an awareness of the need of complexity reduction program growth will compensate gains in security
eventually. Google reports a vulnerability rate in Rust that is
5000x lower than the assumed one in non memory safe languages [41]. With the Android codebase doubling every six
years [42] security vulnerability amount will be back at its
current level within less than 13 doubling cycles or 78 years.

12

The S stands for specification

13
11

This process is neither friction-free nor simple nor guaranteed to
succeed, as of now Rust adoption is negligibly low in the kernel [37]

The "E" stands for embedded referring to the embeddedness of the
program into the real world and the society, not to be confused with the
term embedded system where the term embedded usually refers to the
embeddedness of a computer in a cyber-physical system

13

40

Page 8 of 12

To avoid such a scenario Lehman et al. call for an awareness to that problem, especially in management, which might
be driven by the achievement of short term goals (implementing a feature and reporting success) while neglecting
long term goals (keeping a project manageable) [39].
A programming language is incapable of mitigating these
kind of risks. Culture and paradigms are soft but strong
levers to pivot towards leaner solutions. This is well-known
and asked for in safety standards (ISO 26262-2:2018 5.4.2)
as well as in systems thinking literature [43].

4.3 Rust != Rust
The Rust programming language offers a large utility box. It
is possible to have two very versed developers in Rust, one
being an expert in type state programming while the other
one is very fluent in macro programming. Due to the large
set of language features it is not a given that a Rust programmer may be comfortable in any Rust codebase.
4.3.1 Language Choice Alone is Insufficient
With the term Rust being associated with positive aspects
such as productivity, quality, and safety risks grow that the
mere usage of Rust is used to argue for the existence of
named benefits.
In the most extreme case claims may be made for a C program to confer safety properties commonly associated with
Rust because it is wrapped in one large unsafe extern
"C" block. This would technically be Rust syntax and compiled through a Rust compiler but clearly misses out on the
benefits of Rust. This exaggerated example is made to stress
that it is insufficient to refer to the programming language
used to argue for safety guarantees, even if it brings strong
safety features with it, such as in the case of Rust.
Solid argumentation for system safety needs to be done
along the lines defined by the established safety standards.

5 Rust: Are we Safety/Security Critical yet?
Over the last decade Rust has transformed from being
a niche language, to becoming a realistic alternative for
mainstream development in many application domains. In
context of safety/security critical systems, initiatives like
Ferrocene [44] and the HighTec Rust Development Platform [45] are set-out to facilitate the use of Rust.

5.1 Ferrocene
Ferrocene provides a Rust toolchain pre-qualified to Automotive ISO 26262 ASIL-D, Industrial IEC 61508 (SIL 4),

13

Journal of Signal Processing Systems

(2026) 98:40

and Medical IEC 62304 (Class C) standards. However, the
Rust core library is according to publicly available information currently qualified to IEC 61508 SIL-2, while the
certification obligation for other use lies with the developer.
While Ferrous claims "The amount of pre-certified APIs
is expected to increase in future releases", meeting higher
certification requirements (beyond SIL-2) still remains[46].
Targets are currently limited to ARM v8 (bare-metal/QNX),
ARM v7em (bare-metal), and x86-64 (Linux/QNX). Moreover it is unclear, to which extent pre-qualification applies
to the operating system APIs, as the underlying std is a
super-set of the only partially pre-qualified core library.
In context of Hosted Systems (Section 3.2), this currently
limits the scope of applicability to QNX based platforms
[47] and hardened Linux based distributions (e.g., the Red
Hat In-Vehicle Operating System [48]).
In context of bare metal, Ferrocene is directly applicable
to commonplace v8/v7em microcontrollers, with the caveat
that the certification obligation of libraries (partially including the core library) lies within the responsibility of the
developer.14

5.2 HighTec Rust Development Platform
While publicly available information is scarce, one can conclude that HighTec aims to provide a complete solution for
AUTOSAR based development. In that, they have partnered
with Vector for the AUTOSAR integration [49], directly
addressing one of the challenges mentioned in Section 3.1.2.

5.3 WindRiver/AdaCore
WindRiver/AdaCore provides a Rust development environment suitable for applications that require safety certification, e.g., avionic (DO-178C), rail (EN-50128), space
(ECSS-E-ST-40C and ECSS-Q-ST-80C) [50]. They provide
Rust support for VxWorks 7 RTP: full support via native
APIs, and VxWorks 7 DKM: via no-std target support. The
processes involved certify Rust software in hosted environments that are based on the GNAT (Ada) tool-suite. This is
no coincidence. Both, Ada [51] and Rust try to address shortcomings of C development processes (inherent unsafety,
undefined behaviour) at the language level.

5.4 Safety-Critical Rust Consortium by The Rust
Foundation
The Rust Foundation has announced the Safety-Critical
Rust Consortium in 2024 [52]. Work is done publicly and
all work done there is published under open source licenses.
14

The information of this paragraph is taken from the public documentation, which "might be incomplete or inaccurate" [46].

Journal of Signal Processing Systems

(2026) 98:40

Recent developments show a Rust Gap analysis for the
applicability of Rust under ISO 26262 [53, 54].

5.5 SAE JA1020
SAE International published a first version of their standard
SAE JA1020 - aiming to standardize best practices for the
usage of the Rust language in critical systems. The standard
is not in the public domain but is intellectual property of
SAE International [55, 56]. A published statement is vague
about the contents mentioning recommendations about the
use of macros, unsafe and dependency management [57].

6 Rust Into the Future
In this section, we discuss a set of topics and potential future
directions of Rust to improve reliability towards high assurance, safety and security critical applications.

6.1 Out Of Memory
The assumption of an infallible allocator is problematic for
dependable/high assurance systems. In the following we
propose two approaches to improve the situation.
6.1.1 Heapless
One can from user side opt-out of using the the std lib,
but in many cases, as developers we want the convenience
to use dynamic (heap allocated) data structures (e.g., collections such as Box, Vec, String, Heap). The
Heapless crate [58, 59] offers solutions by providing a set
of dynamic data-structure abstractions backed by stack or
static heap pre-allocations. The underlying allocators are
fallible, producing an Result::Err in case allocation
fails. Unlike the use of a global allocator (as in std), the
developer will get an error for the exact allocator and allocation that caused the issue, which allows the developer
to focus on the code with access to the particular allocator
when searching for allocation bugs (unlike the needle in the
haystack problem, where any dynamic allocation may be
the offender). This works today, and has gained wide uptake
with 35 million downloads.
6.1.2 Fallible Allocator in std
A majority of code written in Rust uses std, thus proposing breaking changes would be hard. A potential alternative
is to retain the current API, while internally re-structuring
the std implementation in an incremental fashion. First
steps in this direction have been taken by the experimental

Page 9 of 12

40

Allocator trait, providing a fallible allocation API. In
the future we foresee the std collections to use the new
Allocator API unwrapping the result, thus retaining backwards compatibility, while incrementally providing fallible
APIs. By being allocator generic, the std collections might
eventually cover all use-cases of the Heapless crate, making
it obsolete.

6.2 Drop
Rust currently allows to opt-out of the drop guarantees,
even in safe code. This essentially allows safe leaking of
memory, which together with the fallible allocator API,
severely hampers guarantees of reliability.
There are indeed cases, for which the programmer may
want to opt-out of the drop guarantees of Rust, (e.g., when
leaking a buffer to hardware or external legacy code), but
we argue that such interactions are inherently unsafe, thus
any code that voluntarily leaks memory should require
unsafe Rust.
This would be a breaking change, requiring a language
edition, to which libraries (including core and std) would
need to be updated. However, occurrences of voluntary leakage are rare, and likely clustered to other unsafe low-level
interaction (e.g., allocator implementations, and external
interfaces). Notice, this does not immediately make Rust
stop leaking memory in safe code (given the default allocator), but prevents misuse of intentional leakage. Provided a
custom allocator with strong re-claim guarantees, leakage
can be prevented altogether. As a consequence, drop guarantees of safe Rust, can be used to ensure, e.g., that un-handled sockets will always be closed, or peripheral devices
automatically set in sleep mode unless a transaction is ongoing, etc., and as such strengthening the deducible properties
of the application.
Alternatively, language guidelines, which are common
in safety-critical development, can be set in place to discourage or prohibit leaking of memory. In Rust, this is easily detectable on a syntax level15, making this a decidable
property.

6.3 Stack Overflow
Stack overflow in Rust is as dangerous regarding UB as in
any of the legacy languages it strives to succeed, assembly,
C, and C++ (MISRA C 2025 Addendum 6 Rule 17.2 [22]).
Today, external tools such as Symex/EASY can be used
for stack-depth and schedulability analysis [60].
If seen as a high-assurance language, the Rust foundation
may consider including stack allocation checking directly
15

searching for terms such as Box::leak or std::mem::forget

13

40

Page 10 of 12

into the obligations of the compiler. One possibility, would be
to adopt a scheme, where the Rust core library provides an
(overridable) default stack allocator (preserving the current
stack allocation semantics). A custom stack allocator would
require the backend to prove that the generated code meets
the transitive stack requirement along each reachable path.
The LLVM backend already supports compile time assessment of per-function stack memory allocation. Unlike C/C++
this is possible since Rust requires all stack allocations to be
sized, thus the generated code is free of dynamic stack allocations using alloca(). Left, to do for the backend would be
to span the call graph in order to give a safe bound, similar to
the cargo-call-stack approach presented in [61, 62].
In case the backend fails to prove a bound (e.g., due to
unknown loop/recursion bounds, function pointers, etc.), a
compiler error could detail the need for additional information. The developer could refine the implementation, e.g.,
by means of const-generics resolved at compile time, helping the backend.
Whether or not stack allocation checking should be
regarded as a language feature depends on which future
direction we want Rust to take.

Journal of Signal Processing Systems

gional Development Fund and the Cybersäkerhetsnod Norr-project
(no. 20366918).
Data Availability No datasets were generated or analysed during the
current study.

Declarations
Competing interests The authors declare no competing interests.
Open Access This article is licensed under a Creative Commons
Attribution 4.0 International License, which permits use, sharing,
adaptation, distribution and reproduction in any medium or format,
as long as you give appropriate credit to the original author(s) and the
source, provide a link to the Creative Commons licence, and indicate
if changes were made. The images or other third party material in this
article are included in the article’s Creative Commons licence, unless
indicated otherwise in a credit line to the material. If material is not
included in the article’s Creative Commons licence and your intended
use is not permitted by statutory regulation or exceeds the permitted
use, you will need to obtain permission directly from the copyright
holder. To view a copy of this licence, visit ​h​t​t​​p​:​/​/​​c​r​e​​a​t​i​​v​e​c​o​m​m​o​n​s​.​o​
r​g​/​l​i​c​e​n​s​e​s​/​b​y​/​4​.​0​/​​​.​​​
