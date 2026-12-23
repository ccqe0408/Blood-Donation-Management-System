import { describe, it, expect } from "vitest";
import { useState } from "react";
import { fireEvent, render, screen } from "@testing-library/react";
import { TitleCaseInput } from "@/components/ui/title-case-input";

function Field() {
  const [value, setValue] = useState("");
  return <TitleCaseInput aria-label="Blood bank" value={value} onValueChange={setValue} />;
}

const box = () => screen.getByRole("textbox", { name: "Blood bank" }) as HTMLInputElement;

describe("TitleCaseInput", () => {
  it("capitalises lowercase words on leaving the field and can undo it", () => {
    render(<Field />);
    fireEvent.change(box(), { target: { value: "hospital tasek KPJ" } });
    fireEvent.blur(box());
    expect(box().value).toBe("Hospital Tasek KPJ");
    expect(screen.getByText(/Capitalised automatically/)).toBeInTheDocument();

    fireEvent.click(screen.getByRole("button", { name: "Undo" }));
    expect(box().value).toBe("hospital tasek KPJ");
    // After an undo the field is left as typed.
    fireEvent.blur(box());
    expect(box().value).toBe("hospital tasek KPJ");
  });

  it("stops changing the field once the admin edits the result", () => {
    render(<Field />);
    fireEvent.change(box(), { target: { value: "selayang" } });
    fireEvent.blur(box());
    expect(box().value).toBe("Selayang");
    fireEvent.change(box(), { target: { value: "selayang hospital" } });
    fireEvent.blur(box());
    expect(box().value).toBe("selayang hospital");
    expect(screen.queryByText(/Capitalised automatically/)).not.toBeInTheDocument();
  });
});
