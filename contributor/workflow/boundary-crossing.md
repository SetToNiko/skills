# Boundary crossing

Back to the file that sent you here.

Use this file when you must change a file outside "Owns" of the contract or of the step. Also use it when you must change a frozen interface. Stop. Do not make the change before the user approves it.

The user can be at work on a different part of the project at this time. A crossing can break that work. Thus, give the user all the facts that the decision needs.

## 1. Prepare

Write these items into the log of the plan, under the heading "Crossing <date>: <file or symbol>":

1. **Why.** The reason that the plan cannot continue inside the boundaries. Give the alternatives inside the boundaries that you examined, and why each one does not work.
2. **Before and after.** The current code and the changed code of each file or symbol that the crossing touches. Show the smallest part of the code that makes the change clear.
3. **Usage guide.** How a future user of this code works with it after the change:
   - the new or changed signature, type, or endpoint
   - a short example of a call, before and after
   - what each current caller must change. Find the callers with a search (`rg -n '<symbol>'`), and give their number and their files.
4. **Risk.** Which other parts of the project the change can break, and how the tests show it.

## 2. Ask the user

Show the four items to the user. Ask one question:
- **Approve the crossing**
- **Do not cross**: you find a different solution inside the boundaries, or you stop the step.
- **Change the contract**: the user gives the change in "Other".

## 3. Record

- **Approve:** add the file to "Owns", or remove the symbol from "Frozen interfaces", only for this crossing. Add a line to "Crossings" in the contract. Then make the change. In parallel mode, send the decision to the implementer.
- **Do not cross:** add the decision to the log. Find a different solution, or mark the step as blocked in the log and tell the user.
- **Change the contract:** change the contract as the user says. Add a line to "Crossings".

Each approval is for this crossing only. It does not approve other crossings.
