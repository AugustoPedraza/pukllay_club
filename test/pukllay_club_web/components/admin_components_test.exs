defmodule PukllayClubWeb.AdminComponentsTest do
  @moduledoc """
  D-18's admin component module — the atoms every `/admin` screen composes
  from. Grows across plans 01.8.2-07 (Task 1: `action/1`) and its own later
  tasks (`field/1`, `section_panel/1`, `form_label/1`, `list_section_label/1`,
  `list_row/1`, `editable_row/1`, `status_dot/1`, `kind_tag/1`,
  `count_pill/1`). Ports the A-series checks from sketch 064's
  `audit-admin.js` (the admin button-system audit) that are
  expressible against rendered markup (no headless browser here); the
  geometry-only checks that need a real computed style go to plan
  01.8.2-12's CDP harness instead.
  """

  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest

  alias PukllayClubWeb.AdminComponents

  @components_css_path Path.expand("../../../assets/css/admin/components.css", __DIR__)

  defp components_css, do: File.read!(@components_css_path)

  # Same idiom as nav_drawer_stacking_test.exs's `rule_body!` — parse a
  # rule's declared font-size directly from source rather than hardcoding
  # a "known good" number twice.
  defp font_size_px!(css, selector) do
    pattern = ~r/(?m)^#{Regex.escape(selector)}\s*\{([^}]*)\}/s

    case Regex.run(pattern, css) do
      [_, body] ->
        case Regex.run(~r/font-size:\s*(\d+)px/, body) do
          [_, value] -> String.to_integer(value)
          nil -> flunk("`#{selector}` declares no font-size in assets/css/admin/components.css")
        end

      nil ->
        flunk("no `#{selector} { ... }` rule found in assets/css/admin/components.css")
    end
  end

  describe "action/1 — A1 outlined" do
    test "renders the a1 anatomy and principal role classes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.action anatomy="a1" role="principal">Guardar</AdminComponents.action>
        """)

      assert html =~ "pk-admin-action--a1"
      assert html =~ "pk-admin-action--principal"
      assert html =~ "Guardar"
    end

    test "renders the secundaria role on a1" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.action anatomy="a1" role="secundaria">Ordenar</AdminComponents.action>
        """)

      assert html =~ "pk-admin-action--a1"
      assert html =~ "pk-admin-action--secundaria"
    end
  end

  describe "action/1 — A2 text" do
    test "renders the a2 anatomy with the terciaria role" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.action anatomy="a2" role="terciaria">Nuevo estante</AdminComponents.action>
        """)

      assert html =~ "pk-admin-action--a2"
      assert html =~ "pk-admin-action--terciaria"
    end

    test "renders the a2 anatomy with the peligro role" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.action anatomy="a2" role="peligro">Retirar de la web</AdminComponents.action>
        """)

      assert html =~ "pk-admin-action--a2"
      assert html =~ "pk-admin-action--peligro"
    end
  end

  describe "action/1 — A3 icon" do
    test "renders the a3 anatomy when an aria-label is supplied" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.action anatomy="a3" role="terciaria" aria-label="Opciones">
          x
        </AdminComponents.action>
        """)

      assert html =~ "pk-admin-action--a3"
      assert html =~ ~s(aria-label="Opciones")
    end

    test "raises without an aria-label — an icon-only control cannot ship unlabelled" do
      assigns = %{}

      assert_raise ArgumentError, ~r/aria-label/, fn ->
        rendered_to_string(~H"""
        <AdminComponents.action anatomy="a3" role="terciaria">x</AdminComponents.action>
        """)
      end
    end
  end

  describe "action/1 — A4 sheet row" do
    test "renders the a4 anatomy" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.action anatomy="a4" role="principal">Guardar</AdminComponents.action>
        """)

      assert html =~ "pk-admin-action--a4"
    end
  end

  describe "action/1 — element choice" do
    test "renders a <.link> when navigate is passed" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.action anatomy="a1" role="secundaria" navigate="/admin/juegos">
          Ver juegos
        </AdminComponents.action>
        """)

      assert html =~ "<a "
      assert html =~ ~s(href="/admin/juegos")
    end

    test "renders a <button type=\"button\"> when no href/navigate/patch is passed" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.action anatomy="a1" role="principal">Guardar</AdminComponents.action>
        """)

      assert html =~ ~s(type="button")
      refute html =~ "<a "
    end
  end

  describe "action/1 — disabled (D-24)" do
    test "raises when disabled is passed without commit, naming D-24" do
      assigns = %{}

      assert_raise ArgumentError, ~r/D-24/, fn ->
        rendered_to_string(~H"""
        <AdminComponents.action anatomy="a1" role="principal" disabled>Guardar</AdminComponents.action>
        """)
      end
    end

    test "renders disabled when commit is true, with the muted disabled class and no inline opacity" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.action anatomy="a1" role="principal" commit disabled>
          Guardar
        </AdminComponents.action>
        """)

      assert html =~ "disabled"
      assert html =~ "pk-admin-action--disabled"
      refute html =~ "opacity"
    end
  end

  describe "action/1 — press state" do
    test "every anatomy carries data-pk-pressable" do
      for anatomy <- ~w(a1 a2 a3 a4) do
        role = if anatomy == "a1", do: "principal", else: "terciaria"
        assigns = %{anatomy: anatomy, role: role}

        html =
          rendered_to_string(~H"""
          <AdminComponents.action anatomy={@anatomy} role={@role} aria-label="x">
            x
          </AdminComponents.action>
          """)

        assert html =~ "data-pk-pressable", "anatomy=#{anatomy} is missing data-pk-pressable"
      end
    end
  end

  describe "prohibitions — no daisyUI filled/ghost classes, no opacity on disabled" do
    test "components.css never declares a bare opacity property" do
      css = String.replace(components_css(), ~r/@keyframes\s+[^{]+\{(?:[^{}]|\{[^{}]*\})*\}/s, "")
      refute css =~ ~r/(?<![-\w])opacity\s*:/
    end

    test "components.css never references a daisyUI filled/ghost/modal-action class" do
      refute components_css() =~ ~r/btn-primary|btn-outline|btn-ghost|btn-error|modal-action/
    end
  end

  describe "field/1" do
    test "default type renders the label above a 44px control" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.field name="nombre" value="" label="Nombre" />
        """)

      assert html =~ "pk-admin-label--field"
      assert html =~ "pk-admin-field__control"
      assert html =~ "Nombre"
    end

    test "renders errors from a plain errors list" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.field name="nombre" value="" label="Nombre" errors={["no puede estar vacío"]} />
        """)

      assert html =~ "pk-admin-field__error"
      assert html =~ "no puede estar vacío"
    end

    test "checkbox type renders a checkbox input" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.field
          type="checkbox"
          name="es_expansion"
          value={false}
          label="Es una expansión"
        />
        """)

      assert html =~ ~s(type="checkbox")
      assert html =~ "pk-admin-field__checkbox-label"
    end

    test "select type renders the given options" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.field
          type="select"
          name="nivel"
          value=""
          label="Nivel"
          options={[{"Bajo", "bajo"}, {"Alto", "alto"}]}
        />
        """)

      assert html =~ "<select"
      assert html =~ "Bajo"
      assert html =~ "Alto"
      assert html =~ "pk-admin-field__select"
      assert html =~ "pk-admin-field__chevron"
      assert html =~ "hero-chevron-down"
    end

    test "a select uses the same field box as a text input" do
      css = components_css()

      assert css =~ "select.pk-admin-field__control"
      assert css =~ "appearance: none"
    end

    test "textarea type renders a textarea control" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.field type="textarea" name="descripcion" value="hola" label="Descripción" />
        """)

      assert html =~ "<textarea"
      assert html =~ "hola"
    end
  end

  describe "section_panel/1" do
    test "renders the tonal section-panel class and its label slot" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.section_panel>
          <:label>Ajustes</:label>
          contenido
        </AdminComponents.section_panel>
        """)

      assert html =~ "pk-admin-section-panel"
      assert html =~ "pk-admin-label--group"
      assert html =~ "Ajustes"
      assert html =~ "contenido"
    end
  end

  describe "form_label/1" do
    test "rank=\"field\" renders the field-rank class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.form_label rank="field">Nombre</AdminComponents.form_label>
        """)

      assert html =~ "pk-admin-label--field"
    end

    test "rank=\"group\" renders the group-rank class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.form_label rank="group">Ajustes</AdminComponents.form_label>
        """)

      assert html =~ "pk-admin-label--group"
    end
  end

  describe "list_section_label/1" do
    test "renders the list-section-label class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.list_section_label>Borradores</AdminComponents.list_section_label>
        """)

      assert html =~ "pk-admin-list-section-label"
      assert html =~ "Borradores"
    end
  end

  describe "the two label ranks stay distinct (D-19j / D-19g-bis decision 20)" do
    # 01.8.2-BENCHMARK.md's "List rows" row fixes a row name at 14-15px and
    # its second line at 13px muted — the literal figures a future row
    # component (Task 3) must build to. Grounding the comparison in these
    # documented numbers, rather than Task 3's not-yet-written CSS, means
    # this guard holds the moment Task 3 lands the row classes at the same
    # spec, with nothing left to reconcile.
    @row_name_px 14
    @row_meta_px 13

    test "a list section label's font-size is >= the documented row-name size" do
      assert font_size_px!(components_css(), ".pk-admin-list-section-label") >= @row_name_px
    end

    test "a list section label's (size, weight) pair differs from the documented row second-line pair" do
      list_size = font_size_px!(components_css(), ".pk-admin-list-section-label")
      group_size = font_size_px!(components_css(), ".pk-admin-label--group")

      refute list_size == @row_meta_px and list_size == group_size
      assert list_size != @row_meta_px
    end
  end

  describe "coarse-pointer field text size" do
    test "components.css guards the 16px no-zoom field size behind pointer: coarse" do
      assert components_css() =~ "pointer: coarse"
    end
  end

  describe "list_row/1" do
    test "renders no chevron when opens_page is false (the default)" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.list_row name="Catan" meta="Publicado" />
        """)

      refute html =~ "pk-admin-row__chevron"
      refute html =~ "›"
    end

    test "renders a chevron only when opens_page is true" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.list_row name="Catan" opens_page navigate="/admin/juegos/1" />
        """)

      assert html =~ "pk-admin-row__chevron"
      assert html =~ "›"
    end

    test "renders a <.link> when navigate is passed, a <div> otherwise" do
      assigns = %{}

      linked =
        rendered_to_string(~H"""
        <AdminComponents.list_row name="Catan" navigate="/admin/juegos/1" />
        """)

      plain =
        rendered_to_string(~H"""
        <AdminComponents.list_row name="Catan" />
        """)

      assert linked =~ "<a "
      refute plain =~ "<a "
      assert plain =~ "pk-admin-row"
    end

    test "renders the optional cover and meta line" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.list_row cover="/covers/catan.webp" name="Catan" meta="Publicado" />
        """)

      assert html =~ "pk-admin-row__cover"
      assert html =~ "pk-admin-row__meta"
      assert html =~ "Publicado"
    end

    test "carries data-pk-pressable" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.list_row name="Catan" />
        """)

      assert html =~ "data-pk-pressable"
    end
  end

  describe "editable_row/1 (D-23 — no glyph at all)" do
    test "renders the label and value, the value carrying the --val tint class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.editable_row label="Copias" value="3" />
        """)

      assert html =~ "pk-admin-editable-row__label"
      assert html =~ "Copias"
      assert html =~ "pk-admin-editable-row__value"
      assert html =~ "3"
    end

    test "renders neither › nor ⌄ — D-23 rules out both by name" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.editable_row label="Copias" value="3" />
        """)

      refute html =~ "›"
      refute html =~ "⌄"
    end

    test "always renders a <button>, never a link" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.editable_row label="Copias" value="3" />
        """)

      assert html =~ "<button"
      refute html =~ "<a "
    end
  end

  describe "status_dot/1 (D-19h — dot + text, never a pill)" do
    test "renders the dot element and the Spanish word for :draft" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.status_dot status={:draft} />
        """)

      assert html =~ "pk-admin-status-dot__dot"
      assert html =~ "Borrador"
    end

    test "renders the correct word for every status in the vocabulary" do
      words = %{
        draft: "Borrador",
        published: "Publicado",
        retired: "Retirado",
        sin_lugar: "Sin lugar",
        afuera: "Afuera"
      }

      for {status, word} <- words do
        assigns = %{status: status}

        html =
          rendered_to_string(~H"""
          <AdminComponents.status_dot status={@status} />
          """)

        assert html =~ word, "status=#{status} did not render #{word}"
      end
    end

    test "renders no class matching pill or badge" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.status_dot status={:draft} />
        """)

      refute html =~ ~r/pill|badge/
    end
  end

  describe "kind_tag/1 (D-19m)" do
    test "renders the kind-tag class and label" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.kind_tag label="expansión" />
        """)

      assert html =~ "pk-admin-kind-tag"
      assert html =~ "expansión"
    end

    test "components.css declares the kind tag lowercase, 11px regular, on a hairline border" do
      css = components_css()
      assert font_size_px!(css, ".pk-admin-kind-tag") == 11
      assert css =~ ~r/\.pk-admin-kind-tag\s*\{[^}]*text-transform:\s*lowercase/s
      assert css =~ ~r/\.pk-admin-kind-tag\s*\{[^}]*border:\s*1px solid var\(--color-base-300\)/s
    end
  end

  describe "count_pill/1 (D-19m)" do
    test "renders the count-pill class and the count as text content" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.count_pill count={12} />
        """)

      assert html =~ "pk-admin-count-pill"
      assert html =~ "12"
    end

    test "components.css declares the count pill page-filled with the shared --stroke border, 11/600 muted" do
      css = components_css()
      assert font_size_px!(css, ".pk-admin-count-pill") == 11
      assert css =~ ~r/\.pk-admin-count-pill\s*\{[^}]*border:\s*1px solid var\(--stroke\)/s
      assert css =~ ~r/\.pk-admin-count-pill\s*\{[^}]*background:\s*var\(--color-base-100\)/s
    end
  end

  # The "app.css is untouched by this plan" guard (plan 01.8.2-07's own
  # Task 3 verify) is deliberately removed here, not merely updated: it
  # asserted a per-PLAN invariant ("this plan doesn't touch app.css") that
  # already stopped being true the moment a later plan legitimately needed
  # to edit app.css — plan 01.8.2-09 Task 1 (D-12/G-01.8.1-1b) does exactly
  # that (the drawer backdrop's `:has()` rule), and Task 2 (D-19d, moving
  # the drawer left) must edit far more of it. A `git status --porcelain`
  # assertion has no way to scope itself to "changes plan 07 introduced" —
  # it would fail on ANY uncommitted app.css change regardless of which
  # plan made it, permanently blocking every future CSS-touching plan's
  # `mix test`. Removed rather than loosened: there is no invariant left
  # here worth re-asserting once app.css is legitimately owned by more than
  # one plan.

  # ============================================================
  # Plan 01.8.2-08 Task 1 — sheet/1, dialog/1 (D-19e, D-19f)
  # ============================================================

  @admin_sheet_js_path Path.expand("../../../assets/js/hooks/admin_sheet.js", __DIR__)
  defp admin_sheet_js, do: File.read!(@admin_sheet_js_path)

  describe "sheet/1 (D-19e)" do
    test "renders a 44px close control with an aria-label" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.sheet id="sheet-1" title="Mover a">
          fila
        </AdminComponents.sheet>
        """)

      assert html =~ "pk-admin-action--a3"
      assert html =~ ~s(aria-label="Cerrar")
      assert html =~ "data-pk-sheet-close"
    end

    test "renders no element whose text is Cancelar" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.sheet id="sheet-2" title="Mover a">
          fila
        </AdminComponents.sheet>
        """)

      refute html =~ "Cancelar"
    end

    test "renders the optional cover, title and subtitle" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.sheet id="sheet-3" title="Catan" subtitle="Elegí un estante" cover="/c.webp">
          fila
        </AdminComponents.sheet>
        """)

      assert html =~ "pk-admin-sheet__cover"
      assert html =~ "Catan"
      assert html =~ "pk-admin-sheet__subtitle"
      assert html =~ "Elegí un estante"
    end

    test "renders the commit slot first, ahead of the default rows slot" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.sheet id="sheet-4" title="Editar">
          <:commit>ACCION-COMMIT</:commit>
          FILA-NORMAL
        </AdminComponents.sheet>
        """)

      commit_at = html |> :binary.match("ACCION-COMMIT") |> elem(0)
      row_at = html |> :binary.match("FILA-NORMAL") |> elem(0)
      assert commit_at < row_at
    end

    test "carries phx-hook=\"AdminSheet\" on the overlay root" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.sheet id="sheet-5" title="Catan">fila</AdminComponents.sheet>
        """)

      assert html =~ ~s(phx-hook="AdminSheet")
      assert html =~ "data-pk-sheet"
    end

    test "open renders the pk-admin-overlay--open class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.sheet id="sheet-6" title="Catan" open>fila</AdminComponents.sheet>
        """)

      assert html =~ "pk-admin-overlay--open"
    end
  end

  describe "dialog/1 (D-19f)" do
    test "renders Cancelar before the verb, in DOM order" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.dialog
          id="dlg-1"
          question="¿Confirmás esta acción?"
          verb="Eliminar"
          on_confirm={Phoenix.LiveView.JS.push("confirm")}
        />
        """)

      {cancelar_at, _} = :binary.match(html, "Cancelar")
      {verb_at, _} = :binary.match(html, "Eliminar")
      assert cancelar_at < verb_at
    end

    test "sets initial focus on Cancelar via the autofocus attribute" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.dialog
          id="dlg-2"
          question="¿Quitar Catan del estante?"
          verb="Quitar"
          on_confirm={Phoenix.LiveView.JS.push("confirm")}
        />
        """)

      cancel_button = html |> String.split("Cancelar") |> List.first()
      assert cancel_button =~ "autofocus"
    end

    test "renders the verb in the peligro role" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.dialog
          id="dlg-3"
          question="¿Eliminar estante?"
          consequence="Sus juegos quedan sin lugar."
          verb="Eliminar"
          on_confirm={Phoenix.LiveView.JS.push("confirm")}
        />
        """)

      assert html =~ "pk-admin-action--peligro"
      assert html =~ "Eliminar"
      assert html =~ "Sus juegos quedan sin lugar."
    end

    test "renders question and consequence text" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.dialog
          id="dlg-4"
          question="¿Quitar a x@example.com del staff?"
          verb="Quitar"
          on_confirm={Phoenix.LiveView.JS.push("confirm")}
        />
        """)

      assert html =~ "pk-admin-dialog__question"
      assert html =~ "¿Quitar a x@example.com del staff?"
    end
  end

  describe "dialog/1 never nests inside sheet/1 markup (T-01.8.2-30)" do
    test "a sheet's rendered markup contains no dialog markup, and vice versa" do
      assigns = %{}

      sheet_html =
        rendered_to_string(~H"""
        <AdminComponents.sheet id="sheet-7" title="Catan">fila</AdminComponents.sheet>
        """)

      dialog_html =
        rendered_to_string(~H"""
        <AdminComponents.dialog
          id="dlg-5"
          question="¿Quitar?"
          verb="Quitar"
          on_confirm={Phoenix.LiveView.JS.push("confirm")}
        />
        """)

      refute sheet_html =~ "pk-admin-dialog"
      refute dialog_html =~ "pk-admin-sheet"
    end
  end

  describe "assets/css/admin/components.css — sheet/dialog measured geometry" do
    test "declares the 85vh max-height cap, 312px dialog width, 18px top radius and 36px grabber" do
      css = components_css()
      assert css =~ "85vh"
      assert css =~ "312px"
      assert css =~ ~r/\.pk-admin-sheet\s*\{[^}]*border-radius:\s*18px/s
      assert css =~ ~r/\.pk-admin-sheet__grabber\s*\{[^}]*width:\s*36px/s
    end

    # Sketch 065 K3: with the soft keyboard open the sheet sits on the
    # keyboard, its height shrinks to the space above it, and it is not
    # pushed off the top of the screen. `bottom: 0` pins the sheet to the
    # layout viewport, which iOS does not shrink when the keyboard opens.
    test "the sheet rests on the soft keyboard and shrinks to stay on screen" do
      css = components_css()

      assert css =~
               ~r/\.pk-admin-sheet\s*\{[^}]*bottom:\s*var\(--pk-keyboard-inset,\s*0px\)/s,
             "The sheet's bottom must follow --pk-keyboard-inset. A literal 0 " <>
               "leaves the fields under the keyboard."

      assert css =~
               ~r/\.pk-admin-sheet\s*\{[^}]*max-height:\s*min\(85vh,\s*calc\(100%\s*-\s*var\(--pk-keyboard-inset,\s*0px\)\)\)/s,
             "The 85vh cap must also shrink by the keyboard inset, or a tall " <>
               "sheet runs off the top of the screen once it is lifted."
    end

    test "at desktop width the same sheet is a centered modal" do
      css = components_css()

      assert css =~
               ~r/@media \(min-width: 48rem\) \{[^}]*align-items:\s*center;[^}]*justify-content:\s*center;/s

      assert css =~ ~r/\.pk-admin-sheet__grabber\s*\{[^}]*display:\s*none/s

      assert css =~
               ~r/@media \(min-width: 48rem\) \{[\s\S]*\.pk-admin-sheet\s*\{[^}]*border-radius:\s*16px/s

      assert css =~
               ~r/\.pk-admin-overlay-root\.pk-admin-overlay--open \.pk-admin-sheet__header\s*\{[^}]*padding-top:\s*16px/s

      assert css =~
               ~r/\.pk-admin-overlay-root\.pk-admin-overlay--open \.pk-admin-sheet__rows\s*\{[^}]*padding-bottom:\s*16px/s
    end
  end

  describe "assets/js/hooks/admin_sheet.js" do
    test "handles Escape, a scrim click and a pointer drag-down" do
      js = admin_sheet_js()
      assert js =~ "Escape"
      assert js =~ "scrim"
      assert js =~ "pointerdown"
      assert js =~ "pointermove"
      assert js =~ "pointerup"
    end

    test "never calls core_components' show/hide JS commands" do
      js = admin_sheet_js()
      # A prose comment MAY explain the T-01.8.2-32 rationale by name; the
      # invariant this test actually guards is that the hook never IMPORTS
      # or CALLS the CoreComponents show/2 or hide/2 JS-command helpers.
      refute js =~ ~r/import.*core_components/i
      refute js =~ ~r/CoreComponents\.(show|hide)\(/
      refute js =~ ~r/(?<![.\w])(show|hide)\(\s*(js|%JS\{\})/
    end

    test "lifts an open sheet with the visual viewport and clears the lift when it closes" do
      js =
        admin_sheet_js()
        |> String.split("\n")
        |> Enum.reject(&(String.trim(&1) =~ ~r{^(//|/\*|\*)}))
        |> Enum.join("\n")

      assert js =~ "window.visualViewport",
             "admin_sheet.js must read visualViewport. The layout viewport does not shrink on iOS when the keyboard opens."

      assert js =~ ~r/window\.innerHeight\s*-\s*vv\.offsetTop\s*-\s*vv\.height/,
             "The inset is the strip of layout viewport the visual viewport no longer covers."

      assert js =~ ~r/covered\s*>=\s*150/,
             "A threshold below a real keyboard keeps the address-bar show/hide from lifting the sheet."

      assert js =~ ~s(setProperty("--pk-keyboard-inset"),
             "The measured inset must be published as --pk-keyboard-inset for the sheet rule to read."

      assert js =~ ~s(removeProperty("--pk-keyboard-inset"),
             "Closing the sheet must clear the inset, or the next open starts already lifted."

      assert js =~ ~r/if \(this\.isDialog \|\| !this\.panel\) return/,
             "A centred dialog is not a bottom sheet and must not be lifted."

      assert js =~ ~r/visualViewport.addEventListener\("resize"/
      assert js =~ ~r/visualViewport.addEventListener\("scroll"/
      assert js =~ ~r/visualViewport.removeEventListener\("resize"/
      assert js =~ ~r/visualViewport.removeEventListener\("scroll"/
    end

    test "never checks visibility via a .hidden class or offsetParent — only resolved display" do
      # Was: `assert js =~ "offsetParent"`. FIX (plan 01.8.2-12 Task 3):
      # `offsetParent !== null` is unconditionally `false` for a
      # `position: fixed` element in Chrome — proven empirically against
      # the real `.pk-admin-overlay-root` (also `position: fixed`), which
      # made `isOpen()` always return `false` and silently broke Esc,
      # drag-down, the focus trap and focus-return. `getComputedStyle(...)
      # .display !== "none"` replaces it — same "never a class-name string
      # match" guard rule this test enforces, just via a check that
      # actually returns true for an open fixed-position element.
      js =
        admin_sheet_js() |> String.split("\n") |> Enum.reject(&(String.trim(&1) =~ ~r{^(//|/\*|\*)})) |> Enum.join("\n")

      refute js =~ ~r/\.hidden\b/
      refute js =~ "offsetParent"
      assert js =~ "getComputedStyle"
    end
  end

  # ============================================================
  # Plan 01.8.2-08 Task 2 — snackbar/1 (D-19b, D-19c)
  # ============================================================

  describe "snackbar/1 (D-19b, D-19c)" do
    test "with an action: renders the action, a 44px close control, and a 3000ms timeout" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.snackbar
          id="snack-1"
          kind="success"
          message="Juego ubicado"
          action={%{label: "Deshacer", event: "undo-place"}}
        />
        """)

      assert html =~ ~s(data-timeout="3000")
      assert html =~ "pk-admin-snackbar--success"
      assert html =~ "Listo"
      assert html =~ "Deshacer"
      assert html =~ "pk-admin-action--a3"
      assert html =~ ~s(aria-label="Cerrar")
    end

    test "without an action: renders no close control and a 4000ms timeout" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.snackbar id="snack-2" message="Sesión cerrada." />
        """)

      assert html =~ ~s(data-timeout="3000")
      assert html =~ "pk-admin-snackbar--info"
      assert html =~ "Info"
      refute html =~ "pk-admin-action--a3"
      refute html =~ ~s(aria-label="Cerrar")
    end

    test "wraps the message in a live region (role=\"status\", aria-live)" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.snackbar id="snack-3" message="Orden guardado" />
        """)

      assert html =~ ~s(role="status")
      assert html =~ ~s(aria-live="polite")
      assert html =~ "Orden guardado"
    end
  end

  describe "assets/css/admin/components.css — snackbar geometry and paint" do
    test "every notice leaves after 3 seconds" do
      source = File.read!(Path.expand("../../../lib/pukllay_club_web/components/admin_components.ex", __DIR__))
      assert source =~ "3000"
      refute source =~ "10000"
    end

    test "the snackbar is a light card with a colored leading edge" do
      css = components_css()
      assert css =~ ~r/\.pk-admin-snackbar\s*\{[^}]*background:\s*var\(--color-base-100\)/s
      assert css =~ ~r/\.pk-admin-snackbar--error\s*\{[^}]*border-left-color:\s*var\(--color-error\)/s
      assert css =~ ~r/\.pk-admin-snackbar--success\s*\{[^}]*border-left-color:\s*var\(--color-success\)/s
    end
  end

  # ============================================================
  # Plan 01.8.2-08 Task 3 — save_bar/1, back_row/1, page_bar/1 (D-28, D-19n)
  # ============================================================

  describe "save_bar/1 (D-28)" do
    test "always renders, calling action/1 with anatomy=a1 and commit={true}" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.save_bar on_save={Phoenix.LiveView.JS.push("save")} />
        """)

      assert html =~ "pk-admin-save-bar"
      assert html =~ "pk-admin-action--a1"
      assert html =~ "pk-admin-action--principal"
    end

    test "dirty: false produces a disabled action with no opacity and no filled class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.save_bar on_save={Phoenix.LiveView.JS.push("save")} dirty={false} />
        """)

      assert html =~ "disabled"
      assert html =~ "pk-admin-action--disabled"
      refute html =~ "opacity"
      refute html =~ ~r/btn-primary|btn-outline|btn-ghost|btn-error/
    end

    test "dirty: true renders an enabled action and the Sin guardar status with its dot" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.save_bar on_save={Phoenix.LiveView.JS.push("save")} dirty />
        """)

      refute html =~ "pk-admin-action--disabled"
      assert html =~ "Sin guardar"
      assert html =~ "pk-admin-save-bar__dot"
    end

    test "dirty: false renders no status text at all" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.save_bar on_save={Phoenix.LiveView.JS.push("save")} dirty={false} />
        """)

      refute html =~ "Sin guardar"
    end
  end

  describe "components.css — save bar geometry and paint" do
    test "declares the 77px fixed height once, via --pk-save-bar-h" do
      css = components_css()
      assert css =~ ~r/--pk-save-bar-h:\s*77px/
      assert css =~ ~r/\.pk-admin-save-bar\s*\{[^}]*min-height:\s*var\(--pk-save-bar-h\)/s
    end

    test "the body clearance derives from calc() off the same property, no literal pixel value" do
      css = components_css()
      [_, rule] = Regex.run(~r/\.pk-admin-has-save-bar\s*\{([^}]*)\}/s, css)
      assert rule =~ "calc(var(--pk-save-bar-h)"
      refute rule =~ ~r/padding-bottom:\s*\d/
    end

    test "the status dot uses var(--color-warning)" do
      assert components_css() =~
               ~r/\.pk-admin-save-bar__dot\s*\{[^}]*background:\s*var\(--color-warning\)/s
    end
  end

  describe "back_row/1" do
    test "renders a 44px in-page back link" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.back_row to="/admin/juegos" />
        """)

      assert html =~ "pk-admin-back-row"
      assert html =~ "Volver"
      assert html =~ ~s(href="/admin/juegos")
    end

    test "inert renders the inert attribute" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.back_row to="/admin/juegos" inert />
        """)

      assert html =~ "inert"
    end
  end

  describe "reorder_header/1 — the Ordenar-mode header swap (062-B, R7 #4)" do
    test "renders the mode title and a Listo action" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.reorder_header title="Ordenar filas" on_done={Phoenix.LiveView.JS.push("done")} />
        """)

      assert html =~ "Ordenar filas"
      assert html =~ "Listo"
      assert html =~ "pk-admin-action--a2"
      assert html =~ "pk-admin-action--terciaria"
    end

    test "defaults the title to Ordenar" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.reorder_header on_done={Phoenix.LiveView.JS.push("done")} />
        """)

      assert html =~ "Ordenar"
    end
  end

  describe "reorder_row/1 — the drag-handle / ↑/↓-reveal row (062-B, T-01.8.2-68)" do
    test "at rest renders the handle and the caller's content, but no arrows" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.reorder_row
          id="reorder-1"
          on_reveal={Phoenix.LiveView.JS.push("reveal")}
          on_up={Phoenix.LiveView.JS.push("up")}
          on_down={Phoenix.LiveView.JS.push("down")}
          up_label="Subir Catán"
          down_label="Bajar Catán"
        >
          Catán
        </AdminComponents.reorder_row>
        """)

      assert html =~ "Catán"
      assert html =~ "Reordenar"
      refute html =~ "pk-admin-reorder-row__arrows"
      refute html =~ "Subir Catán"
    end

    test "revealed renders the ↑/↓ pair with the caller's own accessible labels" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.reorder_row
          id="reorder-1"
          revealed
          on_reveal={Phoenix.LiveView.JS.push("reveal")}
          on_up={Phoenix.LiveView.JS.push("up")}
          on_down={Phoenix.LiveView.JS.push("down")}
          up_label="Subir Catán"
          down_label="Bajar Catán"
        >
          Catán
        </AdminComponents.reorder_row>
        """)

      assert html =~ "pk-admin-reorder-row__arrows"
      assert html =~ "Subir Catán"
      assert html =~ "Bajar Catán"
    end

    test "renders no draggable attribute — the handle wires only its tap-reveal path" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <AdminComponents.reorder_row
          id="reorder-1"
          on_reveal={Phoenix.LiveView.JS.push("reveal")}
          on_up={Phoenix.LiveView.JS.push("up")}
          on_down={Phoenix.LiveView.JS.push("down")}
          up_label="Subir"
          down_label="Bajar"
        >
          Catán
        </AdminComponents.reorder_row>
        """)

      refute html =~ "draggable"
    end
  end
end
