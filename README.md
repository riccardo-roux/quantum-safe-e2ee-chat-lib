# Quantum-Safe E2EE chat
This chat library uses Kyber1024 for encryption, and Dilithium-5 for signatures.

## Usage
To use this library, you should only have 2 tasks to complete :
* use the functions in `src/root.zig`
* define the functions in `src/extern_fns.zig`

## TODO
- [x] Basic send/receive
- [x] Fully quantum-safe
- [x] "Sign then Encrypt" system (hides the cryptographic signature from an attacker)
- [x] Malicious server resistant :
    - [x] Replay attack resistant (timestamp in each message)
    - [x] Messages being signed then encrypted means no one can modify a message or falsify the sender identity
- [x] Receipt confirmation (cryptographically proven by the other peer, no data is sent by the server itself to the client, the server only transmit data from peer to peer)
- [x] Encrypts the most data as possible (TLDR : everything is encrypted besides the target Dilithium pubkey and the XChaCha20Poly1305 public nonce and tag, even the sender could be hidden by implementing a system where each user reads messages from the user using one server, and sends messages to the user using another one, like SimpleX)
    - [x] Size is padded at a fixed size for ALL types of messages (even message confirmations)
    - [x] Signature is encrypted
    - [x] Message type is encrypted
- [x] Resend message feature (for e.g. if the other user is offline), and do not append already received messages, but only send a receipt confirmation
- [ ] Send files (especially big ones) in the same fixed-size independent blocks system ?
- [x] Send fake random-filled messages in random periods to even protect the message count and frequence metadata
- [x] Everytime receving a valid message from the other peer (even a fake/empty one) update the "last online" timestamp => "last online" text
- [ ] Make it possible to choose another target id or server without relaunching the app ?
- [ ] Make it possible to handle several discussions in the same app ?

## Usage
### Library
To build the library :
```sh
zig build
```

### server.zig
To build and run :
```sh
zig build-exe -femit-bin=server -O ReleaseFast server.zig
./server [port]
```

To quickly run :
```sh
zig run -O ReleaseFast server.zig -- [port]
```
