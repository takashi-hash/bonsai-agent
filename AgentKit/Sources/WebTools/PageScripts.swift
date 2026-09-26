/// The JavaScript the browser runs in a page, in its own content world (the page's scripts cannot
/// see or change it). Each is a function body: `callJavaScript` passes the arguments by name.
enum PageScripts {
    /// The attribute that numbers the elements the model may operate. Numbers are valid until the
    /// next snapshot.
    static let refAttribute = "data-bonsai-ref"

    /// Reads the page: title, address, the main text, and up to `limit` elements the model may
    /// operate (form controls first, then links), numbered e1, e2, ….
    static let snapshot = """
        const attribute = "\(refAttribute)";
        document.querySelectorAll("[" + attribute + "]").forEach(e => e.removeAttribute(attribute));
        const visible = e => {
            const box = e.getBoundingClientRect();
            const style = getComputedStyle(e);
            return box.width > 0 && box.height > 0 && style.visibility !== "hidden" && style.display !== "none";
        };
        const kind = e => {
            const tag = e.tagName.toLowerCase();
            const type = (e.getAttribute("type") || "").toLowerCase();
            if (tag === "a" || e.getAttribute("role") === "link") return "link";
            if (tag === "select") return "select";
            if (tag === "textarea" || e.isContentEditable) return "textbox";
            if (tag === "input") {
                if (["submit", "button", "reset", "image"].includes(type)) return "button";
                if (type === "checkbox" || type === "radio") return type;
                return "textbox";
            }
            return "button";
        };
        const submitsPost = e => {
            const form = e.form || e.closest("form");
            if (!form || (form.getAttribute("method") || "get").toLowerCase() !== "post") return false;
            const tag = e.tagName.toLowerCase();
            const type = (e.getAttribute("type") || (tag === "button" ? "submit" : "")).toLowerCase();
            return type === "submit" || type === "image";
        };
        const label = e => (e.getAttribute("aria-label") || e.innerText || e.value || e.placeholder
            || e.title || e.getAttribute("name") || e.getAttribute("alt") || "").trim().replace(/\\s+/g, " ").slice(0, 40);
        const selector = "input:not([type=hidden]), textarea, select, button, [role=button], [contenteditable=true], a[href], [role=link]";
        const candidates = Array.from(document.querySelectorAll(selector)).filter(e => !e.disabled && visible(e));
        const controls = candidates.filter(e => kind(e) !== "link");
        const links = candidates.filter(e => kind(e) === "link");
        const elements = [...controls, ...links].slice(0, limit).map((e, index) => {
            const ref = "e" + (index + 1);
            e.setAttribute(attribute, ref);
            return { ref: ref, kind: kind(e), label: label(e), submitsForm: submitsPost(e) };
        });
        const root = document.querySelector("main, article, [role=main]") || document.body;
        const text = (root ? root.innerText : "").replace(/[ \\t]+\\n/g, "\\n").replace(/\\n{3,}/g, "\\n\\n").trim();
        return { title: document.title, url: location.href, text: text, elements: elements, total: candidates.length };
        """

    /// Marks the page that is open now, so the next page can be told apart from it (a mark set in
    /// this content world lives and dies with the document).
    static let mark = "document.__bonsaiSeen = true; return true;"

    /// "old" while the marked page is still there, then "loading" or "ready" (the text can be read).
    static let state = """
        if (document.__bonsaiSeen) return "old";
        return document.readyState === "loading" ? "loading" : "ready";
        """

    /// Reads a DuckDuckGo HTML results page: up to `limit` results (ads skipped) with the address
    /// they lead to and a short snippet.
    static let searchResults = """
        const results = [];
        for (const link of document.querySelectorAll("a.result__a")) {
            if (results.length >= limit) break;
            if (link.closest(".result--ad")) continue;
            let url = link.href;
            try {
                const target = new URL(link.href).searchParams.get("uddg");
                if (target) url = target;
            } catch (error) {}
            const box = link.closest(".result") || link.parentElement;
            const snippet = box ? box.querySelector(".result__snippet") : null;
            results.push({
                title: link.innerText.trim(),
                url: url,
                snippet: snippet ? snippet.innerText.trim().replace(/\\s+/g, " ").slice(0, 80) : ""
            });
        }
        return results;
        """

    /// Clicks element `ref` (links open in the same page). Returns "ok" or "missing".
    static let click = """
        const e = document.querySelector("[\(refAttribute)=\\"" + ref + "\\"]");
        if (!e) return "missing";
        if (e.tagName.toLowerCase() === "a") e.removeAttribute("target");
        e.scrollIntoView({ block: "center" });
        e.click();
        return "ok";
        """

    /// Puts `text` into element `ref`, the way typing would (so pages that listen for input see it).
    /// Returns "ok", "missing", "notfield", "sensitive" (passwords, card numbers) or "nooption".
    static let fill = """
        const e = document.querySelector("[\(refAttribute)=\\"" + ref + "\\"]");
        if (!e) return "missing";
        const tag = e.tagName.toLowerCase();
        const type = (e.getAttribute("type") || "").toLowerCase();
        const autocomplete = (e.getAttribute("autocomplete") || "").toLowerCase();
        if (type === "password" || autocomplete.startsWith("cc-")) return "sensitive";
        e.focus();
        if (tag === "select") {
            const option = Array.from(e.options).find(o => o.text.trim() === text || o.value === text);
            if (!option) return "nooption";
            e.value = option.value;
        } else if (tag === "input" || tag === "textarea") {
            const prototype = tag === "input" ? HTMLInputElement.prototype : HTMLTextAreaElement.prototype;
            Object.getOwnPropertyDescriptor(prototype, "value").set.call(e, text);
        } else if (e.isContentEditable) {
            e.textContent = text;
        } else {
            return "notfield";
        }
        e.dispatchEvent(new Event("input", { bubbles: true }));
        e.dispatchEvent(new Event("change", { bubbles: true }));
        return "ok";
        """
}
