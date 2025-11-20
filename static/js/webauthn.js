// WebAuthn/Passkey Registration and Authentication

// Convert Base64URL to ArrayBuffer
function base64urlToBuffer(base64url) {
  const base64 = base64url.replace(/-/g, "+").replace(/_/g, "/");
  const binary = atob(base64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes.buffer;
}

// Convert ArrayBuffer to Base64URL
function bufferToBase64url(buffer) {
  const bytes = new Uint8Array(buffer);
  let binary = "";
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=/g, "");
}

// Register a new passkey
async function registerPasskey() {
  try {
    console.log("[WebAuthn] Starting passkey registration...");

    // Step 1: Get challenge from server
    const startResponse = await fetch("/auth/webauthn/register/start", {
      method: "POST",
      credentials: "include",
    });

    if (!startResponse.ok) {
      const error = await startResponse.json();
      throw new Error(error.message || "Failed to start registration");
    }

    const options = await startResponse.json();
    console.log("[WebAuthn] Received challenge:", options);

    if (!options.success) {
      throw new Error(options.message || "Server returned error");
    }

    // Step 2: Create credential with browser WebAuthn API
    const credential = await navigator.credentials.create({
      publicKey: {
        challenge: base64urlToBuffer(options.challenge),
        rp: {
          name: options.rp_name || "Chaufr",
          id: options.rp_id,
        },
        user: {
          id: new TextEncoder().encode(options.user_id),
          name: options.user_id,
          displayName: options.user_id,
        },
        pubKeyCredParams: [
          { type: "public-key", alg: -7 }, // ES256
          { type: "public-key", alg: -257 }, // RS256
        ],
        authenticatorSelection: {
          authenticatorAttachment: "platform", // Use platform authenticator
          requireResidentKey: true,
          residentKey: "required",
          userVerification: "required",
        },
        timeout: 60000,
        attestation: "none",
      },
    });

    console.log("[WebAuthn] Credential created:", credential);

    // Step 3: Send credential to server
    const attestationResponse = credential.response;
    const finishResponse = await fetch("/auth/webauthn/register/finish", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      credentials: "include",
      body: JSON.stringify({
        id: credential.id,
        rawId: bufferToBase64url(credential.rawId),
        type: credential.type,
        response: {
          clientDataJSON: bufferToBase64url(attestationResponse.clientDataJSON),
          attestationObject: bufferToBase64url(
            attestationResponse.attestationObject,
          ),
        },
      }),
    });

    const result = await finishResponse.json();
    console.log("[WebAuthn] Registration result:", result);

    if (result.success) {
      alert("✅ Passkey registered successfully!");
      return result;
    } else {
      throw new Error(result.message || "Registration failed");
    }
  } catch (error) {
    console.error("[WebAuthn] Registration error:", error);
    alert("❌ Passkey registration failed: " + error.message);
    throw error;
  }
}

// Authenticate with passkey
async function authenticatePasskey(email) {
  try {
    console.log("[WebAuthn] Starting passkey authentication for:", email);

    // Step 1: Get challenge from server
    const startResponse = await fetch(
      `/auth/webauthn/authenticate/start?email=${encodeURIComponent(email)}`,
      {
        method: "GET",
        credentials: "include",
      },
    );

    if (!startResponse.ok) {
      const error = await startResponse.json();
      throw new Error(error.message || "Failed to start authentication");
    }

    const options = await startResponse.json();
    console.log("[WebAuthn] Received challenge:", options);

    if (!options.success) {
      throw new Error(options.message || "Server returned error");
    }

    // Step 2: Get credential from authenticator
    const credential = await navigator.credentials.get({
      publicKey: {
        challenge: base64urlToBuffer(options.challenge),
        rpId: options.rp_id,
        allowCredentials: options.credential_ids.map((id) => ({
          type: "public-key",
          id: base64urlToBuffer(id),
        })),
        userVerification: "required",
        timeout: 60000,
      },
    });

    console.log("[WebAuthn] Credential retrieved:", credential);

    // Step 3: Send assertion to server
    const assertionResponse = credential.response;
    const finishResponse = await fetch("/auth/webauthn/authenticate/finish", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      credentials: "include",
      body: JSON.stringify({
        id: credential.id,
        rawId: bufferToBase64url(credential.rawId),
        type: credential.type,
        response: {
          clientDataJSON: bufferToBase64url(assertionResponse.clientDataJSON),
          authenticatorData: bufferToBase64url(
            assertionResponse.authenticatorData,
          ),
          signature: bufferToBase64url(assertionResponse.signature),
          userHandle: assertionResponse.userHandle
            ? bufferToBase64url(assertionResponse.userHandle)
            : null,
        },
      }),
    });

    const result = await finishResponse.json();
    console.log("[WebAuthn] Authentication result:", result);

    if (result.success) {
      alert("✅ Logged in with passkey!");
      window.location.href = "/dashboard";
      return result;
    } else {
      throw new Error(result.message || "Authentication failed");
    }
  } catch (error) {
    console.error("[WebAuthn] Authentication error:", error);
    alert("❌ Passkey authentication failed: " + error.message);
    throw error;
  }
}

// Make functions available globally
window.registerPasskey = registerPasskey;
window.authenticatePasskey = authenticatePasskey;
